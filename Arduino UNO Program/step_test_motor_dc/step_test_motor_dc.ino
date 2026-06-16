/*
  Uji Respons Step Motor DC -- validasi akhir model OEFC
  Ts = 30 ms (Timer1 CTC, sama persis dengan akuisisi PRBS)
  Step: PWM 0 -> 180 (dari diam ke 8.47 V)
*/

const uint8_t PIN_PWM  = 6;        
const uint8_t PIN_ENC  = 3;       
const float   SUPPLY_V = 12.0;     

const float COUNTS_PER_REV = 72.0;  // 36 lubang x 2 tepi (mode CHANGE)
const float TS_S           = 0.050; // 30 ms; 50 ms

const uint8_t PWM_BASE = 60;       // baseline: motor DIAM (0 V)
const uint8_t PWM_STEP = 90;       // setelah step (8.47 V)

const int N_BASE  = 10;        
const int N_TOTAL = 100;           

volatile long encCount   = 0;
volatile bool sampleFlag = false;

enum State { WARMUP, RECORDING };
State state = WARMUP;

void encISR() { encCount++; }                 
ISR(TIMER1_COMPA_vect) { sampleFlag = true; } 

void setup() {
  Serial.begin(115200);
  pinMode(PIN_PWM, OUTPUT);
  pinMode(PIN_ENC, INPUT_PULLUP);
  attachInterrupt(digitalPinToInterrupt(PIN_ENC), encISR, CHANGE);

  // Timer1 mode CTC, periode 30 ms
  // f_tick = 16 MHz / 256 = 62500 Hz ; 62500 * 0.030 = 1875 ; OCR1A = 1874
  noInterrupts();
  TCCR1A = 0; TCCR1B = 0; TCNT1 = 0;
  OCR1A  = 3124; // 1874; 3124
  TCCR1B |= (1 << WGM12);    // mode CTC
  TCCR1B |= (1 << CS12);     // prescaler 256
  TIMSK1 |= (1 << OCIE1A);   // izinkan interupsi compare
  interrupts();

  analogWrite(PIN_PWM, PWM_BASE);  
  Serial.println(F("Motor diam. Ketik 'r' + Enter untuk mulai merekam uji step."));
}

void loop() {
  static int     n         = 0;
  static long    tMs       = 0;
  static uint8_t activePWM = PWM_BASE;

  // ---- menunggu perintah mulai ----
  if (state == WARMUP) {
    if (Serial.available() && Serial.read() == 'r') {
      state = RECORDING;
      n = 0; tMs = 0; activePWM = PWM_BASE;
      analogWrite(PIN_PWM, PWM_BASE);         
      noInterrupts();
      encCount = 0; TCNT1 = 0;
      TIMSK1 |= (1 << OCIE1A);              
      interrupts();
      sampleFlag = false;                   
      Serial.println(F("no\tt_ms\tpwm\tvoltage\tpulses\trpm"));
    }
    return;
  }

  // ---- merekam ----
  if (state == RECORDING && sampleFlag) {
    sampleFlag = false;

    // baca & reset pencacah (interval yg baru berakhir, PWM = activePWM)
    noInterrupts(); long c = encCount; encCount = 0; interrupts();

    float voltage = activePWM / 255.0 * SUPPLY_V;
    float rpm     = (c / COUNTS_PER_REV) * (60.0 / TS_S);

    Serial.print(n);          Serial.print('\t');
    Serial.print(tMs);        Serial.print('\t');
    Serial.print(activePWM);  Serial.print('\t');
    Serial.print(voltage, 4); Serial.print('\t');
    Serial.print(c);          Serial.print('\t');
    Serial.println(rpm, 2);

    n++; tMs += 50;

    // tentukan PWM untuk interval BERIKUTNYA (step terjadi pada n = N_BASE)
    activePWM = (n < N_BASE) ? PWM_BASE : PWM_STEP;
    analogWrite(PIN_PWM, activePWM);

    if (n >= N_TOTAL) {
      analogWrite(PIN_PWM, PWM_BASE);   
      TIMSK1 &= ~(1 << OCIE1A);        
      Serial.println(F("# Selesai"));
      Serial.println(F("Ketik 'r' + Enter untuk mengulang uji step."));
      state = WARMUP;                   
    }
  }
}
