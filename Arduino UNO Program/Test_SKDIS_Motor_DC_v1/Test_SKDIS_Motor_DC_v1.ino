// === Uji Step Motor DC — mulai dengan menekan 'r', bisa diulang ===
// Wiring: COUNT encoder -> pin 3 (INT1), PWM motor -> pin 6

const uint8_t PIN_ENCODER = 3;
const uint8_t PIN_PWM     = 6;       

volatile unsigned long pulseCount = 0;

const unsigned long TS_US      = 30000UL;  
const int           PWM_STEP   = 150;      
const unsigned long PRESTEP_MS = 0;      
const unsigned long RUN_MS     = 4000;    

// === Parameter Encoder ===
// CPR = Counts Per Revolution (jumlah hitungan per putaran penuh)
// Encoder 36 lubang dengan mode CHANGE (naik+turun),
// maka CPR = 36 × 2 = 72.
const float CPR = 72.0;

enum State { IDLE, RUNNING };
State state = IDLE;

unsigned long tStart, nextTick;
int  pwmValue;
bool stepped;

void onPulse() { pulseCount++; }          // hitung setiap transisi (CHANGE)

void startTest() {
  noInterrupts(); pulseCount = 0; interrupts();
  pwmValue = 0;
  stepped  = false;
  analogWrite(PIN_PWM, 0);
  tStart   = millis();
  nextTick = micros();
  Serial.println(F("t_ms\tpulses\tpwm\trpm"));
  state = RUNNING;
}

void stopTest() {
  analogWrite(PIN_PWM, 0);
  Serial.println(F("# selesai"));
  Serial.println(F("# tekan 'r' untuk mengulang"));
  state = IDLE;
}

void setup() {
  Serial.begin(115200);
  pinMode(PIN_ENCODER, INPUT);           
  pinMode(PIN_PWM, OUTPUT);
  analogWrite(PIN_PWM, 0);
  attachInterrupt(digitalPinToInterrupt(PIN_ENCODER), onPulse, CHANGE);
  Serial.println(F("# siap. tekan 'r' untuk memulai uji step."));
}

void loop() {
  // 1) cek perintah serial
  if (Serial.available() > 0) {
    char c = Serial.read();
    if ((c == 'r' || c == 'R') && state == IDLE) startTest();
  }

  // 2) jalankan satu langkah sampling bila waktunya tiba
  if (state == RUNNING && (long)(micros() - nextTick) >= 0) {
    nextTick += TS_US;                  

    unsigned long elapsed = millis() - tStart;

    if (!stepped && elapsed >= PRESTEP_MS) { 
      pwmValue = PWM_STEP;
      analogWrite(PIN_PWM, pwmValue);
      stepped = true;
    }

    noInterrupts();                        
    unsigned long count = pulseCount;
    pulseCount = 0;
    interrupts();

    // Hitung kecepatan motor dalam RPM
    // RPM = (pulsa / CPR) × (60.000.000 / TS_US)
    float rpm = (count / CPR) * (60000000.0 / TS_US);

    Serial.print(elapsed);  Serial.print('\t');
    Serial.print(count);    Serial.print('\t');
    Serial.print(pwmValue); Serial.print('\t');
    Serial.println(rpm, 1); 

    if (elapsed >= PRESTEP_MS + RUN_MS) stopTest();
  }
}