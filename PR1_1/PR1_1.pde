// Process K — Cumulative Evolution  (after Casey Reas, 2005)

final int   N         = 600;
final float SPEED     = 0.12;  // slow — let circles dwell near neighbours
final float MIN_R     = 3;
final float MAX_R     = 38;
final float TOUCH_TOL = 1.5;

final int   LINE_ALPHA   = 30;  // low — density builds through accumulation
final int   CIRCLE_ALPHA = 6;   // very faint — rings emerge over many frames
final int   DOT_ALPHA    = 100;

Element[] els;
int[][]   pairBuf;
float[]   distBuf;
int       pCount;

void setup() {
  size(900, 900);
  background(0);  // set once, never touched again

  int maxPairs = N * (N - 1) / 2;
  pairBuf = new int[maxPairs][2];
  distBuf = new float[maxPairs];

  els = new Element[N];
  for (int i = 0; i < N; i++) {
    float r  = pow(random(1), 1.8) * (MAX_R - MIN_R) + MIN_R;
    float x  = random(r, width  - r);
    float y  = random(r, height - r);
    float vx = random(-SPEED, SPEED);
    float vy = random(-SPEED, SPEED);
    if (abs(vx) < 0.04) vx = SPEED * (vx >= 0 ? 1 : -1);
    if (abs(vy) < 0.04) vy = SPEED * (vy >= 0 ? 1 : -1);
    els[i] = new Element(x, y, r, vx, vy);
  }
}

void draw() {
  // ── NO background() call. Ever. The canvas is permanent. ──────────────

  // Move all elements
  for (int i = 0; i < N; i++) els[i].update();

  // Collect touching pairs and distance range this frame
  float mn = Float.MAX_VALUE;
  float mx = 0;
  pCount = 0;

  for (int i = 0; i < N; i++) {
    Element a = els[i];
    for (int j = i + 1; j < N; j++) {
      Element b = els[j];
      float dx = a.x - b.x;
      float dy = a.y - b.y;
      float d  = sqrt(dx*dx + dy*dy);
      if (d - a.r - b.r <= TOUCH_TOL) {
        pairBuf[pCount][0] = i;
        pairBuf[pCount][1] = j;
        distBuf[pCount]    = d;
        pCount++;
        if (d < mn) mn = d;
        if (d > mx) mx = d;
      }
    }
  }

  // Draw lines — shortest = white, longest = black
  strokeWeight(0.5);
  for (int k = 0; k < pCount; k++) {
    Element a = els[pairBuf[k][0]];
    Element b = els[pairBuf[k][1]];
    int col   = (int)(map(distBuf[k], mn, mx, 255, 0));
    stroke(col, LINE_ALPHA);
    line(a.x, a.y, b.x, b.y);
  }

  // Draw circle perimeters — accumulate as faint rings
  noFill();
  stroke(255, CIRCLE_ALPHA);
  strokeWeight(0.8);
  for (int i = 0; i < N; i++) els[i].drawCircle();

  // Draw center dots
  noStroke();
  fill(255, DOT_ALPHA);
  for (int i = 0; i < N; i++) {
    float dr = max(1.2, els[i].r * 0.07);
    ellipse(els[i].x, els[i].y, dr * 2, dr * 2);
  }
}

void keyPressed() {
  // S = save snapshot (the only output operation)
  if (key == 's' || key == 'S') saveFrame("process7-####.png");
}

class Element {
  float x, y, r, vx, vy;

  Element(float x, float y, float r, float vx, float vy) {
    this.x = x; this.y = y; this.r = r;
    this.vx = vx; this.vy = vy;
  }

  void update() {
    x += vx;
    y += vy;
    if (x - r < 0)      { x = r;        vx =  abs(vx); }
    if (x + r > width)  { x = width-r;  vx = -abs(vx); }
    if (y - r < 0)      { y = r;        vy =  abs(vy); }
    if (y + r > height) { y = height-r; vy = -abs(vy); }
  }

  void drawCircle() {
    ellipse(x, y, r * 2, r * 2);
  }
}
