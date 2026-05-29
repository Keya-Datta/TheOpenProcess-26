# The Open Process

A generative artwork built to investigate how exploratory interaction can be 
developed through the iterative design of computational artworks. Lines spawn 
from a central point, move outward, and leave a permanent mark on the canvas. 
How you move through the space — how close you get, how still you are, how fast 
you move — changes the behaviour and colour of the system in real time.

No two sessions produce the same image.

---

## What you need

**Hardware**
- Arduino Uno R3
- HC-SR04 ultrasonic distance sensor
- Webcam (built-in or external)
- A computer running macOS

**Software**
- [Processing 4](https://processing.org/download) — the visual system runs here
- [Arduino IDE](https://www.arduino.cc/en/software) — to upload the sensor code
- Processing libraries (install via Sketch → Import Library → Manage Libraries):
  - Video Library for Processing 4
  - Serial

---

## Hardware setup

1. Wire the HC-SR04 to the Arduino:
   - Trig → Pin 12
   - Echo → Pin 11
   - VCC → 5V
   - GND → GND

2. Connect the Arduino to your computer via USB.

---

## Running the project

**Step 1 — Upload the Arduino code**
1. Open `arduino_code/ultrasonicSensor.ino` in the Arduino IDE
2. Select your board: Tools → Board → Arduino Uno
3. Select your port: Tools → Port → (the one that appears when Arduino is plugged in)
4. Click Upload

**Step 2 — Find your serial port index**
1. Open the Processing sketch in `final_artefact/`
2. Run it once — the console will print a numbered list of available serial ports
3. Find the one that matches your Arduino (usually labelled `usbmodem` on Mac)
4. In the sketch, update this line to match its index number:
```java
   port = new Serial(this, Serial.list()[4], 9600);
```
   Change `[4]` to whichever number your Arduino appears as.

**Step 3 — Run the sketch**
1. Make sure the Arduino is connected and the sensor code is uploaded
2. Press Run in Processing
3. Stand in front of the webcam and sensor

---

## How it works

The system reads two inputs simultaneously:

| Input | What it reads | What it controls |
|---|---|---|
| Ultrasonic sensor | Your distance from the sensor | Speed, alignment, deviation of the lines |
| Webcam | Your presence and movement | Colour saturation and palette |

**Distance zones**
- **Far (>150cm)** — lines move slowly
- **Mid (50–150cm)** — lines begin to align into streams
- **Close (<50cm)** — lines deviate and marks build heavier

**Presence states**
- **Absent** — greyscale
- **Present but still** — cool blue-grey tones
- **Moving** — red and gold

---

## Privacy

The webcam and sensor inputs are processed in real time and used only to drive 
the visual system. No data is recorded, stored, or transmitted. When the sketch 
closes, nothing is retained.

---

## Controls

| Key | Action |
|---|---|
| `R` | Reset canvas — clears all marks and restarts |
| `S` | Save a PNG of the current canvas |

---

## Project structure

```
THE-OPEN-PROCESS/
├── arduino_code/
│   └── ultrasonicSensor.ino   — sensor code, runs on Arduino
├── final_artefact/
│   └── final_artefact.pde     — main Processing sketch
├── Iterations/                — development versions 1 through 3b
└── README.md
```

---

## Troubleshooting

**No sensor / running with defaults**  
If no Arduino is detected at startup, the sketch continues with distance fixed 
at 200cm — FAR zone, minimum energy. If the Arduino is connected but the sensor 
is not wired correctly, the system may receive zero or invalid values and behave 
as if something is extremely close. If the behaviour looks wrong on startup, 
check the sensor wiring first, then the serial port index.

**No camera detected**  
The system will run in mono palette with no saturation response. Check that 
your webcam is connected and not in use by another application.

**Lines not appearing**  
If the canvas looks blank, press `R` to reset. On first run the system needs 
a few seconds to initialise the background model before presence detection 
activates.
