// ============================================================
// HC-SR04 Ultrasonic Sensor — Basic Distance Reading
// Sends raw distance in cm to Processing via Serial at 9600 baud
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
  // clear trigger to ensure a clean pulse
  digitalWrite(trigPin, LOW);
  delayMicroseconds(2);

  // send 10 microsecond HIGH pulse to trigger sensor
  digitalWrite(trigPin, HIGH);
  delayMicroseconds(10);
  digitalWrite(trigPin, LOW);

  // read echo pin — returns travel time of reflected sound in microseconds
  duration = pulseIn(echoPin, HIGH);

  // convert to cm: sound travels at 0.034 cm/microsecond, divided by 2 for return trip
  distance = duration * 0.034 / 2;

  // send raw value to Processing — no processing done on Arduino
  Serial.println(distance);

  delay(100);  // 100ms interval — 10 readings per second
}