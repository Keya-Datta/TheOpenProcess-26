// ============================================================
// HC-SR04 Ultrasonic Sensor — Basic Distance Reading
// ============================================================

const int trigPin = 12;
const int echoPin = 11;

long duration;
float distance;

void setup() {
  Serial.begin(9600);
  pinMode(trigPin, OUTPUT);
  pinMode(echoPin, INPUT);
}

void loop() {
  // clear trigger
  digitalWrite(trigPin, LOW);
  delayMicroseconds(2);

  // send 10 microsecond pulse
  digitalWrite(trigPin, HIGH);
  delayMicroseconds(10);
  digitalWrite(trigPin, LOW);

  // read echo — returns time in microseconds
  duration = pulseIn(echoPin, HIGH);

  // convert to cm
  distance = duration * 0.034 / 2;

  Serial.println(distance);
  delay(100);
}
