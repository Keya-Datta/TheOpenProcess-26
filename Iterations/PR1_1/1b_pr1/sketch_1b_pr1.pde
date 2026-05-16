//!!!!!!!!!!!!!!!!!!!!!!!!!!!
// ============================================================
// ELEMENT 5 — F2 + B1 + B5 + B6 + B7 + COLOUR
============================================================

int NUM_LINES = 600;
Line[] lines;
float spawnRadius = 50;
PGraphics buffer;

void setup() {
  size(1080, 1080);
  smooth(4);
  buffer = createGraphics(width, height);
  buffer.beginDraw();
  buffer.background(255);
  buffer.endDraw();

  lines = new Line[NUM_LINES];
  for (int i = 0; i < NUM_LINES; i++) {
    float sa     = random(TWO_PI);                        // random point on ring
    float x      = width/2  + cos(sa) * spawnRadius;
    float y      = height/2 + sin(sa) * spawnRadius;
    float length = random(40, 120);
    lines[i] = new Line(x, y, sa, length);               // angle = outward from center
  }
}

void draw() {

  // B6 — detect intersections and align
  for (int i = 0; i < NUM_LINES; i++) {
    for (int j = i + 1; j < NUM_LINES; j++) {
      if (lines[i].intersects(lines[j])) {
        lines[i].alignTo(lines[j]);
        lines[j].alignTo(lines[i]);
      }
    }
  }

  // update positions
  for (Line l : lines) l.update();

  // draw into accumulation buffer
  buffer.beginDraw();
  for (Line l : lines) l.display(buffer);
  buffer.endDraw();

  // composite to screen
  background(255);
  image(buffer, 0, 0);
}

void keyPressed() {
  if (key == 'r' || key == 'R') setup();
  if (key == 's' || key == 'S') saveFrame("element5_####.png");
}

class Line {
  float x, y;
  float angle;
  float spawnAngle;     // original direction at spawn
  float length;
  float currentLength;
  float speed;
  float currentSpeed;

  Line(float _x, float _y, float _angle, float _length) {
    x = _x;
    y = _y;
    angle = _angle;
    spawnAngle = _angle;  // record spawn direction
    length = _length;
    currentLength = 0;
    speed = random(0.5, 2.0);
    currentSpeed = speed;
  }

  void deviate() {
    angle += random(-0.1, 0.1);
  }

  void update() {
    deviate();

    float prevX = x, prevY = y;
    x += cos(angle) * speed;
    y += sin(angle) * speed;
    currentSpeed = dist(x, y, prevX, prevY);  // actual speed this frame

    currentLength = lerp(currentLength, length, 0.08);

    float half = currentLength / 2;
    if (x + half < 0 || x - half > width ||
        y + half < 0 || y - half > height) {
      float sa = random(TWO_PI);
      x = width/2  + cos(sa) * spawnRadius;
      y = height/2 + sin(sa) * spawnRadius;
      angle = sa;
      spawnAngle = sa;
      currentLength = 0;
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
    angle += diff * 0.03;
  }

  // rendering rule — deviation from spawn angle maps to gray value
  void display(PGraphics pg) {
    float diff = abs(angle - spawnAngle);
    while (diff > PI) diff -= PI;
    float lightness = map(diff, 0, PI/2, 15, 85);

    // speed maps to hue — slow=blue, fast=amber
    // use two anchors to avoid passing through green
    float h;
    if (currentSpeed < 1.25) {
      h = map(currentSpeed, 0.5, 1.25, 220, 260);  // slow = blue range
    } else {
      h = map(currentSpeed, 1.25, 2.0, 30, 40);    // fast = amber range
    }

    pg.colorMode(HSB, 360, 100, 100, 100);
    pg.stroke(h, 18, lightness, 22);  // saturation 18 — colour as accent only
    pg.strokeWeight(1);

    float dx = cos(angle) * currentLength / 2;
    float dy = sin(angle) * currentLength / 2;
    pg.line(x - dx, y - dy, x + dx, y + dy);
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
