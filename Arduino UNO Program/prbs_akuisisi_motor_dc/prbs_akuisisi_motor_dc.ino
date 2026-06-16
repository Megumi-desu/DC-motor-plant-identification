// =====================================================================
//  Akuisisi Data Identifikasi Motor DC - Sinyal PRBS (N = 8)
//  Plant : Arduino UNO + driver L298 + encoder optik (36 lubang)
//  Wiring: COUNT encoder -> pin 3 (INT1), PWM motor -> pin 6
//          LCD paralel RS=8, E=9, D4=10, D5=11, D6=12, D7=13
// =====================================================================

#include <LiquidCrystal.h>

// LCD paralel: RS=8, E=9, D4=10, D5=11, D6=12, D7=13
LiquidCrystal lcd(8, 9, 10, 11, 12, 13);

const uint8_t PIN_ENCODER = 3;     
const uint8_t PIN_PWM     = 6;    

volatile unsigned long pulseCount = 0;    

// --- Parameter eksperimen ---
const unsigned long TS_US     = 30000UL;  
const uint8_t  P_DIV          = 2;         
const uint8_t  PWM_BIAS       = 150;    
const uint8_t  PWM_LOW        = 120;       
const uint8_t  PWM_HIGH       = 180;     
const float    SUPPLY_V       = 12.0;    
const uint8_t  ENCODER_HOLES  = 36;      
const uint8_t  COUNTS_PER_REV = ENCODER_HOLES * 2;  // mode CHANGE: 2 edge per lubang = 72
const uint16_t SEQ_LEN        = 255;       // panjang sekuens N=8 (2^8 - 1)
const uint8_t  N_PERIODS      = 2;        
const unsigned long WARMUP_MS = 1000;      

const unsigned long TOTAL_SAMPLES =
      (unsigned long)SEQ_LEN * N_PERIODS * P_DIV;   // 255 * 2 * 2 = 1020 sampel

enum State { IDLE, WARMUP, RUNNING };
State state = IDLE;

uint8_t  lfsr;                      
uint8_t  prbsBit;                   
unsigned long nextTick, warmupStart, sampleIdx;
uint8_t  subTick, pwmValue;

// ISR encoder: hitung setiap transisi (mode CHANGE)
void onPulse() { pulseCount++; }

// LFSR maksimal 8-bit, tap pada posisi 8,4,3,2 (konsisten dgn tabel referensi)
uint8_t prbsNext() {
  uint8_t newbit = ((lfsr >> 7) ^ (lfsr >> 3) ^ (lfsr >> 2) ^ (lfsr >> 1)) & 0x01;
  lfsr = (lfsr << 1) | newbit;
  return lfsr & 0x01;               
}

void beginPRBS() {
  noInterrupts(); pulseCount = 0; interrupts();
  lfsr      = 0xFF;                   
  subTick   = 0;
  sampleIdx = 0;
  prbsBit   = prbsNext();             
  pwmValue  = prbsBit ? PWM_HIGH : PWM_LOW;
  analogWrite(PIN_PWM, pwmValue);
  nextTick  = micros() + TS_US;       
  Serial.println(F("no\tt_ms\tbit\tpwm\tvoltage\tpulses\trpm"));
  state = RUNNING;
}

void stopRun() {
  analogWrite(PIN_PWM, 0);
  Serial.println(F("# selesai"));
  lcd.clear(); lcd.print("Selesai");
  lcd.setCursor(0, 1); lcd.print("Tekan r ulang");
  state = IDLE;
}

void setup() {
  Serial.begin(115200);
  pinMode(PIN_ENCODER, INPUT);        
  pinMode(PIN_PWM, OUTPUT);
  analogWrite(PIN_PWM, 0);
  attachInterrupt(digitalPinToInterrupt(PIN_ENCODER), onPulse, CHANGE);

  lcd.begin(16, 2);
  lcd.print("Siap PRBS N=8");
  lcd.setCursor(0, 1); lcd.print("Tekan r");
  Serial.println(F("# siap. tekan 'r' untuk akuisisi PRBS."));
}

void loop() {
  // 1) Cek perintah serial
  if (Serial.available() > 0) {
    char c = Serial.read();
    if ((c == 'r' || c == 'R') && state == IDLE) {
      lcd.clear(); lcd.print("Warm-up...");    
      analogWrite(PIN_PWM, PWM_BIAS);
      warmupStart = millis();
      state = WARMUP;
    }
  }

  // 2) Warm-up ke titik operasi, lalu mulai PRBS
  if (state == WARMUP && (millis() - warmupStart >= WARMUP_MS)) {
    lcd.clear(); lcd.print("Merekam PRBS...");   
    beginPRBS();
  }

  // 3) Loop sampling deterministik 
  if (state == RUNNING && (long)(micros() - nextTick) >= 0) {
    nextTick += TS_US;

    // Baca & reset penghitung pulsa secara atomik
    noInterrupts();
    unsigned long count = pulseCount;
    pulseCount = 0;
    interrupts();

    // Keluaran dipisah TAB: no  t_ms  bit  pwm  voltage  pulses  rpm
    unsigned long t_ms = sampleIdx * (TS_US / 1000UL);
    float voltage = pwmValue * (SUPPLY_V / 255.0);   
    float rpm = (float)count / COUNTS_PER_REV * (60000000.0 / TS_US);  
    Serial.print(sampleIdx + 1); Serial.print('\t');  
    Serial.print(t_ms);          Serial.print('\t');  
    Serial.print(prbsBit);       Serial.print('\t');  
    Serial.print(pwmValue);      Serial.print('\t');  
    Serial.print(voltage, 4);    Serial.print('\t');  
    Serial.print(count);         Serial.print('\t');   
    Serial.println(rpm, 2);                           

    sampleIdx++;
    if (sampleIdx >= TOTAL_SAMPLES) { stopRun(); return; }

    // Perbarui PRBS tiap P_DIV sampel (pembagi frekuensi clock)
    subTick++;
    if (subTick >= P_DIV) {
      subTick = 0;
      prbsBit  = prbsNext();
      pwmValue = prbsBit ? PWM_HIGH : PWM_LOW;
      analogWrite(PIN_PWM, pwmValue);
    }
  }
}
