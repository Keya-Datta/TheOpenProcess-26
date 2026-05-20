// ============================================================
// ELEMENT 5 — ITERATION 3B
// Ultrasonic sensor replaces UI entirely
// Distance = speed, alignment rate, deviation (note: need to adjust ratios for evolution effect, too slow)
// Webcam stays for saturation + palette
// ============================================================

import controlP5.*;
import processing.video.*;
import processing.serial.*;

// ── serial ───────────────────────────────────────────────────
Serial port;
float distance    = 200;   // default far
boolean serialReady = false;

// ── webcam ───────────────────────────────────────────────────
Capture cam;
PImage prevFrame;
PImage bgModel;
boolean camReady      = false;
boolean bgInitialized = false;
float motionLevel     = 0;
float bgDiff          = 0;
float saturation      = 5;
int   palette         = 3;

// ── system ───────────────────────────────────────────────────
int PANEL_W = 220;
int SIM_W   = 1080;
int SIM_H   = 1080;

Line[] lines;
PGraphics buffer;

float spawnRadius = 50;
float deviateMag  = 0.05;
float speedMax    = 0.5;
float alignRate   = 0.01;
int   numLines    = 600;
float strokeAlpha = 22;

void setup() {
  pixelDensity(1);
  size(1300, 1080);
  smooth(4);

  // serial — print ports to console, adjust index if needed
  printArray(Serial.list());
  try {
    port = new Serial(this, Serial.list()[4], 9600);
    port.bufferUntil('\n');
    serialReady = true;
  } catch (Exception e) {
    println("No serial device found — running with defaults");
  }

  // webcam
  String[] cameras = Capture.list();
  if (cameras != null && cameras.length > 0) {
    cam = new Capture(this, cameras[0]);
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

// ── distance → parameter mapping ─────────────────────────────
void mapDistanceToParams() {

  // speed — full range, always active
  // far=slow, close=fast
  speedMax = map(distance, 150, 5, 0.5, 4.0);
  speedMax = constrain(speedMax, 0.5, 4.0);

  // alignment rate — active in mid zone (50-150cm)
  // closer = stronger alignment
  if (distance > 150) {
    alignRate = 0.01;
  } else if (distance > 50) {
    alignRate = map(distance, 150, 50, 0.01, 0.15);
  } else {
    alignRate = 0.15;
  }

  // deviation — active in close zone (<50cm)
  // closest = maximum chaos
  if (distance > 50) {
    deviateMag = 0.05;
  } else {
    deviateMag = map(distance, 50, 2, 0.05, 0.4);
    deviateMag = constrain(deviateMag, 0.05, 0.4);
  }
}

// ── zone from distance ────────────────────────────────────────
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
    lines[i] = new Line(x, y, sa, random(40, 120));
  }
}

void resetBuffer() {
  buffer = createGraphics(SIM_W, SIM_H);
  buffer.beginDraw();
  buffer.background(255);
  buffer.endDraw();
}

void draw() {

  // webcam update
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

  // map distance to parameters
  mapDistanceToParams();

  // webcam drives saturation + palette
  boolean isPresent = bgDiff      > 0.08;
  boolean isMoving  = motionLevel > 0.04;
  if      (!isPresent)  palette = 3;
  else if (!isMoving)   palette = 0;
  else                  palette = 2;
  saturation = lerp(saturation, targetSaturation(), 0.03);

  // B6
  for (int i = 0; i < numLines; i++) {
    for (int j = i + 1; j < numLines; j++) {
      if (lines[i].intersects(lines[j])) {
        lines[i].alignTo(lines[j]);
        lines[j].alignTo(lines[i]);
      }
    }
  }

  for (Line l : lines) l.update();

  buffer.beginDraw();
  for (Line l : lines) l.display(buffer);
  buffer.endDraw();

  background(20);
  image(buffer, PANEL_W, 0);

  // panel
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

  // sensor section
  noStroke();
  fill(120);
  textSize(10);
  text("SENSOR", 20, 90);

  fill(getZoneColor());
  textSize(11);
  text(getZone(), 20, 110);

  // distance bar
  fill(80);
  textSize(9);
  text("DISTANCE: " + nf(distance, 1, 1) + "cm", 20, 128);
  fill(50);
  rect(20, 134, 180, 6);
  fill(getZoneColor());
  rect(20, 134, map(distance, 400, 0, 0, 180), 6);

  // mapped parameter readouts
  stroke(60);
  strokeWeight(1);
  line(20, 158, PANEL_W - 20, 158);
  noStroke();

  drawParam("SPEED",     nf(speedMax,   1, 2), 172, 192);
  drawParam("ALIGNMENT", nf(alignRate,  1, 3), 215, 235);
  drawParam("DEVIATION", nf(deviateMag, 1, 3), 258, 278);

  // zone mapping guide
  stroke(60);
  strokeWeight(1);
  line(20, 300, PANEL_W - 20, 300);
  noStroke();
  fill(100);
  textSize(9);
  text("FAR  >150cm   speed", 20, 318);
  text("MID  50-150   alignment", 20, 332);
  text("CLOSE <50cm   deviation", 20, 346);

  // webcam section
  stroke(60);
  strokeWeight(1);
  line(20, 368, PANEL_W - 20, 368);
  noStroke();
  fill(120);
  textSize(10);
  text("WEBCAM", 20, 388);

  String stateLabel = "ABSENT";
  color  stateCol   = color(80);
  if (camReady) {
    if      (isPresent && isMoving) { stateLabel = "MOVING";  stateCol = color(200, 120, 60); }
    else if (isPresent)             { stateLabel = "PRESENT"; stateCol = color(100, 160, 200); }
  }
  fill(stateCol);
  textSize(11);
  text(stateLabel, 20, 408);

  fill(80);
  textSize(9);
  text("MOTION", 20, 425);
  fill(50);
  rect(20, 430, 180, 6);
  fill(200, 140, 60);
  rect(20, 430, 180 * motionLevel, 6);

  fill(100);
  textSize(9);
  text("SAT: " + nf(saturation, 1, 1), 20, 450);

  String[] paletteNames = {"COOL-WARM", "PURPLE-GREEN", "RED-GOLD", "MONO"};
  text("PALETTE: " + paletteNames[palette], 20, 466);

  fill(camReady    ? color(100, 180, 100) : color(180, 80, 80));
  text(camReady    ? "CAM ACTIVE"    : "NO CAMERA",   20, 482);
  fill(serialReady ? color(100, 180, 100) : color(180, 80, 80));
  text(serialReady ? "SENSOR ACTIVE" : "NO SENSOR",   20, 498);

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
  if (key == 's' || key == 'S') saveFrame("element5_iter3b_####.png");
}

// ============================================================
// CLASS: Line
// ============================================================
class Line {
  float x, y;
  float angle, spawnAngle;
  float length, currentLength;
  float speed, currentSpeed;

  Line(float _x, float _y, float _angle, float _length) {
    x = _x; y = _y;
    angle = spawnAngle = _angle;
    length = _length;
    currentLength = 0;
    speed = random(0.5, speedMax);
    currentSpeed = speed;
  }

  void deviate() {
    angle += random(-deviateMag, deviateMag);
  }

  void update() {
    deviate();
    float prevX = x, prevY = y;
    x += cos(angle) * speed;
    y += sin(angle) * speed;
    currentSpeed = dist(x, y, prevX, prevY);
    currentLength = lerp(currentLength, length, 0.08);

    float simCX = PANEL_W + SIM_W / 2;
    float simCY = SIM_H / 2;
    float half  = currentLength / 2;

    if (x - PANEL_W + half < 0 || x - PANEL_W - half > SIM_W ||
        y + half < 0           || y - half > SIM_H) {
      float sa = random(TWO_PI);
      x = simCX + cos(sa) * spawnRadius;
      y = simCY + sin(sa) * spawnRadius;
      angle = spawnAngle = sa;
      currentLength = 0;
      speed = random(0.5, speedMax);
    }
  }

  void alignTo(Line other) {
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
    float diff = abs(angle - spawnAngle);
    while (diff > PI) diff -= PI;
    float lightness = map(diff, 0, PI/2, 15, 85);

    float h = getPaletteHue();

    pg.colorMode(HSB, 360, 100, 100, 100);
    pg.stroke(h, saturation, lightness, strokeAlpha);
    pg.strokeWeight(1);

    float bx = x - PANEL_W;
    float by = y;
    float dx = cos(angle) * currentLength / 2;
    float dy = sin(angle) * currentLength / 2;
    pg.line(bx - dx, by - dy, bx + dx, by + dy);
  }

  float getPaletteHue() {
    boolean slow = currentSpeed < speedMax * 0.6;
    switch (palette) {
      case 0:
        return slow ?
          map(currentSpeed, 0.2, speedMax * 0.6, 220, 260) :
          map(currentSpeed, speedMax * 0.6, speedMax, 30, 40);
      case 1:
        return slow ?
          map(currentSpeed, 0.2, speedMax * 0.6, 270, 290) :
          map(currentSpeed, speedMax * 0.6, speedMax, 100, 140);
      case 2:
        return slow ?
          map(currentSpeed, 0.2, speedMax * 0.6, 0, 15) :
          map(currentSpeed, speedMax * 0.6, speedMax, 35, 50);
      case 3:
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
