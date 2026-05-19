// ============================================================
// ELEMENT 5 — ITERATION 3A
// Three-state presence: absent / still / moving
// Palette tied to presence state automatically
// ============================================================

import controlP5.*;
import processing.video.*;

ControlP5 cp5;
Capture cam;
PImage prevFrame;
PImage bgModel;
boolean camReady      = false;
boolean bgInitialized = false;

float motionLevel  = 0;
float bgDiff       = 0;
float saturation   = 5;
int   palette      = 3;

int PANEL_W = 220;
int SIM_W   = 1080;
int SIM_H   = 1080;

Line[] lines;
PGraphics buffer;

float spawnRadius = 50;
float deviateMag  = 0.1;
float speedMax    = 2.0;
float alignRate   = 0.03;
int   numLines    = 600;
float strokeAlpha = 22;

void setup() {
  pixelDensity(1);
  size(1300, 1080);
  smooth(4);

  String[] cameras = Capture.list();
  if (cameras != null && cameras.length > 0) {
    cam = new Capture(this, cameras[0]);
    cam.start();
    prevFrame = createImage(cam.width, cam.height, RGB);
    bgModel   = createImage(cam.width, cam.height, RGB);
    camReady  = true;
  }

  cp5 = new ControlP5(this);
  cp5.setAutoDraw(false);

  addButtonPair("speedUp",   "speedDown",   20, 200);
  addButtonPair("alignUp",   "alignDown",   20, 360);
  addButtonPair("deviateUp", "deviateDown", 20, 520);

  cp5.addButton("resetSketch")
     .setPosition(20, height - 55)
     .setSize(180, 30)
     .setLabel("RESET")
     .setColorBackground(color(40))
     .setColorForeground(color(70))
     .setColorActive(color(100));

  initLines();
  resetBuffer();
}

void addButtonPair(String upName, String downName, float x, float y) {
  cp5.addButton(upName)
     .setPosition(x, y)
     .setSize(85, 24)
     .setLabel("+")
     .setColorBackground(color(50))
     .setColorForeground(color(80))
     .setColorActive(color(140));
  cp5.addButton(downName)
     .setPosition(x + 95, y)
     .setSize(85, 24)
     .setLabel("-")
     .setColorBackground(color(50))
     .setColorForeground(color(80))
     .setColorActive(color(140));
}

// ── callbacks ─────────────────────────────────────────────────
void speedUp()     { speedMax   = constrain(speedMax   + 0.2,  0.2, 8.0); }
void speedDown()   { speedMax   = constrain(speedMax   - 0.2,  0.2, 8.0); }
void alignUp()     { alignRate  = constrain(alignRate  + 0.01, 0.01, 0.2); }
void alignDown()   { alignRate  = constrain(alignRate  - 0.01, 0.01, 0.2); }
void deviateUp()   { deviateMag = constrain(deviateMag + 0.01, 0.01, 0.5); }
void deviateDown() { deviateMag = constrain(deviateMag - 0.01, 0.01, 0.5); }
void resetSketch() { resetBuffer(); initLines(); }

// ── camera analysis ───────────────────────────────────────────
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

// ── three-state saturation ────────────────────────────────────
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

  // derive state
  boolean isPresent = bgDiff      > 0.08;
  boolean isMoving  = motionLevel > 0.04;

  // palette tied to state
  if      (!isPresent)           palette = 3;  // absent  → mono
  else if (!isMoving)            palette = 0;  // present → cool-warm
  else                           palette = 2;  // moving  → red-gold

  // smooth saturation toward target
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

  drawParam("SPEED",     nf(speedMax,   1, 2), 120, 175);
  drawParam("ALIGNMENT", nf(alignRate,  1, 3), 280, 335);
  drawParam("DEVIATION", nf(deviateMag, 1, 3), 440, 495);

  // webcam section
  stroke(60);
  strokeWeight(1);
  line(20, 615, PANEL_W - 20, 615);
  noStroke();
  fill(120);
  textSize(10);
  text("WEBCAM", 20, 635);

  // state label
  String stateLabel = "ABSENT";
  color  stateCol   = color(80);
  if (camReady) {
    if      (isPresent && isMoving) { stateLabel = "MOVING";  stateCol = color(200, 120, 60); }
    else if (isPresent)             { stateLabel = "PRESENT"; stateCol = color(100, 160, 200); }
    else                            { stateLabel = "ABSENT";  stateCol = color(100); }
  }
  fill(stateCol);
  textSize(11);
  text(stateLabel, 20, 658);

  // motion bar
  noStroke();
  fill(80);
  textSize(9);
  text("MOTION", 20, 675);
  fill(50);
  rect(20, 680, 180, 6);
  fill(200, 140, 60);
  rect(20, 680, 180 * motionLevel, 6);

  // readouts
  noStroke();
  fill(100);
  textSize(9);
  text("SAT: " + nf(saturation, 1, 1), 20, 700);

  String[] paletteNames = {"COOL-WARM", "PURPLE-GREEN", "RED-GOLD", "MONO"};
  fill(100);
  text("PALETTE: " + paletteNames[palette], 20, 716);

  fill(camReady ? color(100, 180, 100) : color(180, 80, 80));
  textSize(9);
  text(camReady ? "CAM ACTIVE" : "NO CAMERA", 20, 732);

  noStroke();
  fill(70);
  textSize(10);
  text("[S] save", 20, height - 20);

  cp5.draw();
}

void drawParam(String label, String val, float labelY, float valY) {
  noStroke();
  fill(130);
  textSize(9);
  textAlign(LEFT);
  text(label, 20, labelY);
  fill(220);
  textSize(15);
  text(val, 20, valY);
}

void keyPressed() {
  if (key == 's' || key == 'S') saveFrame("element5_iter3a_####.png");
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
      case 0: // cool-warm: blue to amber
        return slow ?
          map(currentSpeed, 0.2, speedMax * 0.6, 220, 260) :
          map(currentSpeed, speedMax * 0.6, speedMax, 30, 40);
      case 1: // purple to green
        return slow ?
          map(currentSpeed, 0.2, speedMax * 0.6, 270, 290) :
          map(currentSpeed, speedMax * 0.6, speedMax, 100, 140);
      case 2: // red to gold
        return slow ?
          map(currentSpeed, 0.2, speedMax * 0.6, 0, 15) :
          map(currentSpeed, speedMax * 0.6, speedMax, 35, 50);
      case 3: // mono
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
