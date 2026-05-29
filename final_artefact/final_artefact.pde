// ============================================================
// ELEMENT 5 — THE OPEN PROCESS — FINAL ARTEFACT
// F2 (Line) + B1 (movement) + B5 (spawn ring) + B6 (alignment) + B7 (deviation)
// Ultrasonic sensor: speed / alignment / deviation across three zones
// Webcam: saturation + palette via three-state presence detection
// Accumulation buffer: permanent mark record, unique per session
// ============================================================

import processing.video.*;
import processing.serial.*;

// ── serial ───────────────────────────────────────────────────
Serial port;
float distance      = 200;        // default: far, system runs at minimum energy
boolean serialReady = false;

// ── webcam ───────────────────────────────────────────────────
Capture cam;
PImage prevFrame;
PImage bgModel;
boolean camReady      = false;
boolean bgInitialized = false;
float motionLevel     = 0;        // frame differencing: detects movement
float bgDiff          = 0;        // background model diff: detects presence
float saturation      = 5;        // current saturation, lerps toward target
int   palette         = 3;        // 0=cool-warm, 2=red-gold, 3=mono

// ── system ───────────────────────────────────────────────────
int PANEL_W = 220;
int SIM_W   = 1080;
int SIM_H   = 1080;

Line[] lines;
PGraphics buffer;                 // accumulation buffer — marks never erased

float spawnRadius     = 50;
float deviateMag      = 0.05;
float speedMax        = 0.5;
float alignRate       = 0.01;
int   numLines        = 150;
float strokeAlpha     = 12;

// ── lifecycle radii ───────────────────────────────────────────
// R2/R3 split the population: half fade early, half fade late
// R4 is the hard boundary — all lines respawn beyond this
float innerFadeRadius = 160;
float outerFadeRadius = 280;
float vanishRadius    = 480;
float saturationAge   = 80;       // frames to reach full colour (~1.3s at 60fps)

void setup() {
  pixelDensity(1);                // required: prevents retina coordinate mismatch
  size(1300, 1080);
  smooth(4);

  printArray(Serial.list());
  try {
    port = new Serial(this, Serial.list()[4], 9600);
    port.bufferUntil('\n');
    serialReady = true;
  } catch (Exception e) {
    println("No serial device found — running with defaults");
  }

  String[] cameras = Capture.list();
  if (cameras != null && cameras.length > 0) {
    cam       = new Capture(this, cameras[0]);
    cam.start();
    prevFrame = createImage(cam.width, cam.height, RGB);
    bgModel   = createImage(cam.width, cam.height, RGB);
    camReady  = true;
  }

  initLines();
  resetBuffer();
}

// ── serial event ─────────────────────────────────────────────
void serialEvent(Serial p) {
  try {
    String raw = trim(p.readStringUntil('\n'));
    if (raw != null && raw.length() > 0) {
      distance = float(raw);
      distance = constrain(distance, 2, 400);
    }
  } catch (Exception e) {}
}

// ── easing helpers ────────────────────────────────────────────
float smoothstep(float t) {        // symmetric ease-in-out — governs speed
  t = constrain(t, 0, 1);
  return t * t * (3 - 2 * t);
}

float easeOut(float t) {           // fast change early, settles — governs alignment
  t = constrain(t, 0, 1);
  return 1 - pow(1 - t, 2);
}

float easeIn(float t) {            // defined but unused — deviation is linear
  t = constrain(t, 0, 1);
  return t * t;
}

// ── distance → parameter mapping ─────────────────────────────
// Sensor owns three parameters across three spatial zones:
// FAR (>150cm): speed only — approach always accelerates the system
// MID (50–150cm): alignment rate — field coheres with proximity
// CLOSE (<50cm): deviation + strokeAlpha — disorder builds at close range
void mapDistanceToParams() {

  // speed — smoothstep: symmetric feel on approach and retreat
  float tSpeed = constrain(map(distance, 150, 5, 0, 1), 0, 1);
  speedMax = map(smoothstep(tSpeed), 0, 1, 0.5, 6.0);

  // alignment — easeOut: coheres quickly, settles at threshold
  if (distance > 150) {
    alignRate = 0.01;
  } else if (distance > 50) {
    float tAlign = constrain(map(distance, 150, 50, 0, 1), 0, 1);
    alignRate = map(easeOut(tAlign), 0, 1, 0.01, 0.15);
  } else {
    alignRate = 0.15;
  }

  // deviation + strokeAlpha — linear: steady proportional ramp through close zone
  if (distance > 50) {
    deviateMag  = 0.05;
    strokeAlpha = 12;
  } else {
    float tClose = constrain(map(distance, 50, 2, 0, 1), 0, 1);
    deviateMag  = map(tClose, 0, 1, 0.05, 0.2);
    strokeAlpha = lerp(12, 55, tClose);
  }
}

// ── zone helpers ─────────────────────────────────────────────
String getZone() {
  if (distance > 150) return "FAR";
  if (distance > 50)  return "MID";
  return                     "CLOSE";
}

color getZoneColor() {
  if (distance > 150) return color(80);
  if (distance > 50)  return color(100, 160, 200);
  return                     color(200, 120, 60);
}

// ── webcam analysis ───────────────────────────────────────────
// Two signals computed per frame by sampling every sixth pixel:
// motionLevel — frame diff, detects movement
// bgDiff — background model diff, detects presence regardless of stillness
// Background model absorbs stable pixels slowly (0.005/frame);
// does not absorb during motion — prevents a still person disappearing
void analyseCamera() {
  cam.loadPixels();
  prevFrame.loadPixels();
  bgModel.loadPixels();

  float motionTotal = 0;
  float bgTotal     = 0;
  int   step        = 6;
  int   count       = 0;

  for (int i = 0; i < cam.pixels.length; i += step) {
    float curr = brightness(cam.pixels[i]);
    float prev = brightness(prevFrame.pixels[i]);
    float bg   = brightness(bgModel.pixels[i]);

    motionTotal += abs(curr - prev);
    bgTotal     += abs(curr - bg);

    if (abs(curr - prev) < 15) {
      float r = lerp(red(bgModel.pixels[i]),   red(cam.pixels[i]),   0.005);
      float g = lerp(green(bgModel.pixels[i]), green(cam.pixels[i]), 0.005);
      float b = lerp(blue(bgModel.pixels[i]),  blue(cam.pixels[i]),  0.005);
      bgModel.pixels[i] = color(r, g, b);
    }
    count++;
  }

  bgModel.updatePixels();
  motionLevel = constrain((motionTotal / count) / 255.0 * 14, 0, 1);
  bgDiff      = constrain((bgTotal     / count) / 255.0 * 8,  0, 1);
}

// ── saturation target ─────────────────────────────────────────
// Three states: ABSENT → 5 (near mono), PRESENT → 25, MOVING → 25–80
// Current saturation lerps toward target at 0.06/frame
float targetSaturation() {
  if (!camReady) return 5;
  boolean isPresent = bgDiff      > 0.08;
  boolean isMoving  = motionLevel > 0.04;
  if (!isPresent) return 5;
  if (!isMoving)  return 25;
  return map(motionLevel, 0.04, 1, 25, 80);
}

void initLines() {
  lines = new Line[numLines];
  for (int i = 0; i < numLines; i++) {
    float sa = random(TWO_PI);
    float x  = PANEL_W + SIM_W/2 + cos(sa) * spawnRadius;
    float y  = SIM_H/2 + sin(sa) * spawnRadius;
    lines[i] = new Line(x, y, sa, random(40, 120), random(0, saturationAge));
  }
}

void resetBuffer() {
  buffer = createGraphics(SIM_W, SIM_H);
  buffer.beginDraw();
  buffer.background(255);
  buffer.endDraw();
}

void draw() {

  if (camReady && cam.available()) {
    if (!bgInitialized) {
      bgModel.copy(cam, 0, 0, cam.width, cam.height,
                       0, 0, cam.width, cam.height);
      bgInitialized = true;
    }
    prevFrame.copy(cam, 0, 0, cam.width, cam.height,
                       0, 0, cam.width, cam.height);
    cam.read();
    analyseCamera();
  }

  mapDistanceToParams();

  // webcam drives colour; sensor drives behaviour — two channels, no crossover
  boolean isPresent = bgDiff      > 0.08;
  boolean isMoving  = motionLevel > 0.04;
  if      (!isPresent)  palette = 3;   // ABSENT  → mono
  else if (!isMoving)   palette = 0;   // PRESENT → cool-warm
  else                  palette = 2;   // MOVING  → red-gold
  saturation = lerp(saturation, targetSaturation(), 0.06);

  // B6: contact alignment — pairs checked every frame
  for (int i = 0; i < numLines; i++) {
    for (int j = i + 1; j < numLines; j++) {
      if (lines[i].intersects(lines[j])) {
        lines[i].alignTo(lines[j]);
        lines[j].alignTo(lines[i]);
      }
    }
  }

  for (Line l : lines) l.update();

  // draw to accumulation buffer — marks permanent, canvas is the session record
  buffer.beginDraw();
  for (Line l : lines) l.display(buffer);
  buffer.endDraw();

  background(20);
  image(buffer, PANEL_W, 0);

  // ── panel ────────────────────────────────────────────────
  noStroke();
  fill(20);
  rect(0, 0, PANEL_W, height);

  fill(200);
  textSize(11);
  textAlign(LEFT);
  text("ELEMENT 5", 20, 40);
  fill(120);
  textSize(10);
  text("F2 + B1 + B5 + B6 + B7", 20, 56);
  stroke(60);
  strokeWeight(1);
  line(20, 68, PANEL_W - 20, 68);

  noStroke();
  fill(120);
  textSize(10);
  text("SENSOR", 20, 90);
  fill(getZoneColor());
  textSize(11);
  text(getZone(), 20, 110);

  fill(80);
  textSize(9);
  text("DISTANCE: " + nf(distance, 1, 1) + "cm", 20, 128);
  fill(50);
  rect(20, 134, 180, 6);
  fill(getZoneColor());
  rect(20, 134, map(distance, 400, 0, 0, 180), 6);

  stroke(60);
  strokeWeight(1);
  line(20, 158, PANEL_W - 20, 158);
  noStroke();

  drawParam("SPEED",        nf(speedMax,    1, 2), 172, 192);
  drawParam("ALIGNMENT",    nf(alignRate,   1, 3), 215, 235);
  drawParam("DEVIATION",    nf(deviateMag,  1, 3), 258, 278);
  drawParam("STROKE ALPHA", nf(strokeAlpha, 1, 1), 301, 321);

  stroke(60);
  strokeWeight(1);
  line(20, 343, PANEL_W - 20, 343);
  noStroke();
  fill(100);
  textSize(9);
  text("R1 spawn:      " + nf(spawnRadius,     1, 0) + "px", 20, 361);
  text("R2 early fade: " + nf(innerFadeRadius, 1, 0) + "px", 20, 375);
  text("R3 late fade:  " + nf(outerFadeRadius, 1, 0) + "px", 20, 389);
  text("R4 vanish:     " + nf(vanishRadius,    1, 0) + "px", 20, 403);

  stroke(60);
  strokeWeight(1);
  line(20, 420, PANEL_W - 20, 420);
  noStroke();
  fill(120);
  textSize(10);
  text("WEBCAM", 20, 440);

  String stateLabel = "ABSENT";
  color  stateCol   = color(80);
  if (camReady) {
    if      (isPresent && isMoving) { stateLabel = "MOVING";  stateCol = color(200, 120, 60); }
    else if (isPresent)             { stateLabel = "PRESENT"; stateCol = color(100, 160, 200); }
  }
  fill(stateCol);
  textSize(11);
  text(stateLabel, 20, 460);

  fill(80);
  textSize(9);
  text("MOTION", 20, 477);
  fill(50);
  rect(20, 482, 180, 6);
  fill(200, 140, 60);
  rect(20, 482, 180 * motionLevel, 6);

  fill(100);
  textSize(9);
  text("SAT: " + nf(saturation, 1, 1), 20, 502);

  String[] paletteNames = {"COOL-WARM", "PURPLE-GREEN", "RED-GOLD", "MONO"};
  text("PALETTE: " + paletteNames[palette], 20, 518);

  fill(camReady    ? color(100, 180, 100) : color(180, 80, 80));
  text(camReady    ? "CAM ACTIVE"    : "NO CAMERA",   20, 534);
  fill(serialReady ? color(100, 180, 100) : color(180, 80, 80));
  text(serialReady ? "SENSOR ACTIVE" : "NO SENSOR",   20, 550);

  noStroke();
  fill(70);
  textSize(10);
  text("[R] reset  [S] save", 20, height - 20);
}

void drawParam(String label, String val, float labelY, float valY) {
  noStroke();
  fill(100);
  textSize(9);
  textAlign(LEFT);
  text(label, 20, labelY);
  fill(220);
  textSize(13);
  text(val, 20, valY);
}

void keyPressed() {
  if (key == 'r' || key == 'R') { resetBuffer(); initLines(); }
  if (key == 's' || key == 'S') saveFrame("the_open_process_####.png");
}

// ============================================================
// CLASS: Line
// ============================================================
class Line {
  float x, y;
  float angle, spawnAngle;
  float length, currentLength;
  float speed, currentSpeed;
  float age;
  float lineSat;
  float myFadeRadius;    // each line assigned R2 or R3 at spawn

  Line(float _x, float _y, float _angle, float _length, float _startAge) {
    x = _x; y = _y;
    angle = spawnAngle = _angle;
    length = _length;
    currentLength = 0;
    speed = random(0.5, speedMax);
    currentSpeed = speed;
    age = _startAge;
    lineSat = saturation * constrain(age / saturationAge, 0, 1);
    myFadeRadius = (random(1) < 0.5) ? innerFadeRadius : outerFadeRadius;
  }

  void respawn() {
    float sa    = random(TWO_PI);
    float simCX = PANEL_W + SIM_W / 2;
    float simCY = SIM_H / 2;
    x = simCX + cos(sa) * spawnRadius;
    y = simCY + sin(sa) * spawnRadius;
    angle = spawnAngle = sa;
    currentLength = 0;
    speed = random(0.5, speedMax);
    age = 0;
    lineSat = 0;
    myFadeRadius = (random(1) < 0.5) ? innerFadeRadius : outerFadeRadius;
  }

  void deviate() {
    angle += random(-deviateMag, deviateMag);    // B7
  }

  void update() {
    age++;
    // colour is earned through travel — builds over saturationAge frames
    lineSat = saturation * constrain(age / saturationAge, 0, 1);

    deviate();
    float prevX = x, prevY = y;
    x += cos(angle) * speed;                     // B1
    y += sin(angle) * speed;
    currentSpeed = dist(x, y, prevX, prevY);
    currentLength = lerp(currentLength, length, 0.08);

    // B5 modified: respawn at ring radius rather than toroidal wrap
    float bx = x - PANEL_W;
    float by = y;
    float d  = dist(bx, by, SIM_W / 2.0, SIM_H / 2.0);
    if (d > vanishRadius) respawn();
  }

  void alignTo(Line other) {                     // B6
    float diff = other.angle - angle;
    while (diff >  PI) diff -= TWO_PI;
    while (diff < -PI) diff += TWO_PI;
    float diffFlipped = (other.angle + PI) - angle;
    while (diffFlipped >  PI) diffFlipped -= TWO_PI;
    while (diffFlipped < -PI) diffFlipped += TWO_PI;
    if (abs(diffFlipped) < abs(diff)) diff = diffFlipped;
    angle += diff * alignRate;
  }

  void display(PGraphics pg) {
    float bx = x - PANEL_W;
    float by = y;
    float cx = SIM_W / 2.0;
    float cy = SIM_H / 2.0;
    float d  = dist(bx, by, cx, cy);

    // alpha: full inside this line's fade radius, dissolves to zero at R4
    float alpha;
    if (d < myFadeRadius) {
      alpha = strokeAlpha;
    } else {
      float tFade = map(d, myFadeRadius, vanishRadius, 0, 1);
      alpha = strokeAlpha * (1.0 - tFade);
    }
    alpha = max(0, alpha);

    // rendering rule: deviation from spawn angle maps to lightness
    // aligned to origin = dark, pulled far by contact = light
    float diff = abs(angle - spawnAngle);
    while (diff > PI) diff -= PI;
    float lightness = map(diff, 0, PI/2, 15, 65);

    float h = getPaletteHue(diff);

    pg.colorMode(HSB, 360, 100, 100, 100);
    pg.stroke(h, lineSat, lightness, alpha);
    pg.strokeWeight(1.5);

    float dx = cos(angle) * currentLength / 2;
    float dy = sin(angle) * currentLength / 2;
    pg.line(bx - dx, by - dy, bx + dx, by + dy);
  }

  // hue driven by webcam motionLevel — fully decoupled from sensor
  float getPaletteHue(float diff) {
    float devT = constrain(diff / (PI / 2), 0, 1);
    float base, spread;
    switch (palette) {
      case 0:  // COOL-WARM: blue (still) → amber (moving)
        base   = map(motionLevel, 0, 1, 230, 35);
        spread = map(devT, 0, 1, -12, 12);
        return base + spread;
      case 1:  // PURPLE-GREEN
        base   = map(motionLevel, 0, 1, 275, 115);
        spread = map(devT, 0, 1, -10, 10);
        return base + spread;
      case 2:  // RED-GOLD: gold (still) → red (moving)
        base   = map(motionLevel, 0, 1, 45, 5);
        spread = map(devT, 0, 1, -8, 8);
        return base + spread;
      case 3:  // MONO
        return 0;
      default: return 220;
    }
  }

  boolean intersects(Line other) {
    float ax1 = x - cos(angle) * currentLength / 2;
    float ay1 = y - sin(angle) * currentLength / 2;
    float ax2 = x + cos(angle) * currentLength / 2;
    float ay2 = y + sin(angle) * currentLength / 2;
    float bx1 = other.x - cos(other.angle) * other.currentLength / 2;
    float by1 = other.y - sin(other.angle) * other.currentLength / 2;
    float bx2 = other.x + cos(other.angle) * other.currentLength / 2;
    float by2 = other.y + sin(other.angle) * other.currentLength / 2;
    float d1x = ax2 - ax1, d1y = ay2 - ay1;
    float d2x = bx2 - bx1, d2y = by2 - by1;
    float cross = d1x * d2y - d1y * d2x;
    if (abs(cross) < 0.0001) return false;
    float t = ((bx1 - ax1) * d2y - (by1 - ay1) * d2x) / cross;
    float u = ((bx1 - ax1) * d1y - (by1 - ay1) * d1x) / cross;
    return t >= 0 && t <= 1 && u >= 0 && u <= 1;
  }
}
