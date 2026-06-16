// =====================================================================
//  Akuisisi Data Identifikasi Motor DC - Sinyal PRBS (N = 8)
//  >> Versi HARDWARE TIMER INTERRUPT (Timer1 CTC) <<
//  Plant : Arduino UNO + driver L298 + encoder optik (36 lubang)
//  Wiring: COUNT encoder -> pin 3 (INT1), PWM motor -> pin 6
//          LCD paralel RS=8, E=9, D4=10, D5=11, D6=12, D7=13
//
//  CATATAN:
//  - Timer1 dikonfigurasi dalam mode CTC (Clear Timer on Compare Match)
//  - Prescaler 256, OCR1A = 1874 → interval tepat 30 ms
//  - ISR hanya membaca data & menggerakkan PRBS/PWM
// =====================================================================

#include <LiquidCrystal.h>

// LCD paralel: RS=8, E=9, D4=10, D5=11, D6=12, D7=13
LiquidCrystal lcd(8, 9, 10, 11, 12, 13);

const uint8_t PIN_ENCODER = 3;     
const uint8_t PIN_PWM     = 6;     

volatile unsigned long pulseCount = 0;   

// --- Parameter eksperimen ---
const unsigned long TS_US     = 50000UL;   // Ts = 30 ms; 50 ms
const uint8_t  P_DIV          = 2;      
const uint8_t  PWM_BIAS       = 60;     
const uint8_t  PWM_LOW        = 60;      
const uint8_t  PWM_HIGH       = 90;      
const float    SUPPLY_V       = 12.0;    
const uint8_t  ENCODER_HOLES  = 36;       
const uint8_t  COUNTS_PER_REV = ENCODER_HOLES * 2; 
const uint16_t SEQ_LEN        = 255;       // panjang sekuens N=8 (2^8 - 1)
const uint8_t  N_PERIODS      = 2;       
const unsigned long WARMUP_MS = 5000;    

const unsigned long TOTAL_SAMPLES =
      (unsigned long)SEQ_LEN * N_PERIODS * P_DIV;   // 255 * 2 * 2 = 1020 sampel

// --- Konfigurasi Timer1 CTC ---
// Prescaler = 256, F_CPU = 16 MHz
// OCR1A = (F_CPU / prescaler) * Ts_detik - 1
//       = (16000000 / 256) * 0.030 - 1
//       = 62500 * 0.030 - 1
//       = 1875 - 1 = 1874
const uint16_t TIMER1_TOP = 3124; // 30ms->1874; 50ms->3124

// --- State machine ---
enum State { IDLE, WARMUP, RUNNING, FINISHED };
volatile State state = IDLE;

// --- PRBS & kontrol ---
uint8_t  lfsr;                      
uint8_t  prbsBit;                  
uint8_t  subTick, pwmValue;
volatile unsigned long sampleIdx;

unsigned long warmupStart;

// --- Buffer data: ISR → loop() ---
// ISR menyimpan data sampel di sini, loop() membacanya untuk Serial.print()
typedef struct {
  unsigned long idx;
  uint8_t  bit_val;
  uint8_t  pwm_val;
  unsigned long count;
} SampleData;

volatile SampleData sampleBuf;
volatile bool dataReady = false;

// ISR encoder: hitung setiap transisi (mode CHANGE)
void onPulse() { pulseCount++; }

// LFSR maksimal 8-bit, tap pada posisi 8,4,3,2
uint8_t prbsNext() {
  uint8_t newbit = ((lfsr >> 7) ^ (lfsr >> 3) ^ (lfsr >> 2) ^ (lfsr >> 1)) & 0x01;
  lfsr = (lfsr << 1) | newbit;
  return lfsr & 0x01;             
}

// Konfigurasi & kontrol Timer1
void timer1Start() {
  noInterrupts();
  TCCR1A = 0;                                    // Normal port operation
  TCCR1B = (1 << WGM12) | (1 << CS12);           // CTC mode, prescaler 256
  OCR1A  = TIMER1_TOP;                           // Top value → 30 ms
  TCNT1  = 0;                                    // Reset counter
  TIFR1  = (1 << OCF1A);                         // Clear pending interrupt flag
  TIMSK1 = (1 << OCIE1A);                        // Enable Compare Match A interrupt
  interrupts();
}

void timer1Stop() {
  TIMSK1 = 0;                         // Disable Timer1 interrupt
  TCCR1B = 0;                         // Stop Timer1 clock
}

// =====================================================================
// ISR Timer1 Compare Match A — dipanggil setiap 30 ms oleh hardware
// Durasi ISR ini sangat singkat (~10 µs), jadi encoder interrupt
// yang terlewat sangat minimal.
// =====================================================================
ISR(TIMER1_COMPA_vect) {
  if (state != RUNNING) return;

  // 1) Baca & reset penghitung pulsa
  unsigned long count = pulseCount;
  pulseCount = 0;

  // 2) Simpan data sampel ke buffer untuk loop()
  sampleBuf.idx     = sampleIdx;
  sampleBuf.bit_val = prbsBit;
  sampleBuf.pwm_val = pwmValue;
  sampleBuf.count   = count;
  dataReady         = true;

  // 3) Naikkan indeks & cek apakah sudah selesai
  sampleIdx++;
  if (sampleIdx >= TOTAL_SAMPLES) {
    analogWrite(PIN_PWM, 0);         
    timer1Stop();                    
    state = FINISHED;              
    return;
  }

  // 4) Perbarui PRBS tiap P_DIV sampel (pembagi frekuensi clock)
  subTick++;
  if (subTick >= P_DIV) {
    subTick  = 0;
    prbsBit  = prbsNext();
    pwmValue = prbsBit ? PWM_HIGH : PWM_LOW;
    analogWrite(PIN_PWM, pwmValue); 
  }
}

// =====================================================================
// Mulai akuisisi PRBS
// =====================================================================
void beginPRBS() {
  noInterrupts(); pulseCount = 0; interrupts();
  lfsr      = 0xFF;                 
  subTick   = 0;
  sampleIdx = 0;
  dataReady = false;
  prbsBit   = prbsNext();            
  pwmValue  = prbsBit ? PWM_HIGH : PWM_LOW;
  analogWrite(PIN_PWM, pwmValue);
  Serial.println(F("no\tt_ms\tbit\tpwm\tvoltage\tpulses\trpm"));
  state = RUNNING;
  timer1Start();                     
}

// =====================================================================
// Setup
// =====================================================================
void setup() {
  Serial.begin(115200);
  pinMode(PIN_ENCODER, INPUT);       
  pinMode(PIN_PWM, OUTPUT);
  analogWrite(PIN_PWM, 0);
  attachInterrupt(digitalPinToInterrupt(PIN_ENCODER), onPulse, CHANGE);

  lcd.begin(16, 2);
  lcd.print("Siap PRBS N=8");
  lcd.setCursor(0, 1); lcd.print("Tekan r");
  Serial.println(F("# siap. tekan 'r' untuk akuisisi PRBS. [Timer1 HW Interrupt]"));
}

// =====================================================================
// Loop — hanya menangani UI, serial command, dan cetak data
// =====================================================================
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

  // 3) Cetak data saat ISR menyiapkan sampel baru
  if (dataReady) {
    // Salin data volatile ke variabel lokal secara atomik
    noInterrupts();
    unsigned long idx   = sampleBuf.idx;
    uint8_t  bit_val    = sampleBuf.bit_val;
    uint8_t  pwm_val    = sampleBuf.pwm_val;
    unsigned long count = sampleBuf.count;
    dataReady = false;
    interrupts();

    // Hitung kolom turunan
    unsigned long t_ms = idx * (TS_US / 1000UL);
    float voltage = pwm_val * (SUPPLY_V / 255.0);      
    float rpm = (float)count / COUNTS_PER_REV * (60000000.0 / TS_US);  

    // Cetak: no  t_ms  bit  pwm  voltage  pulses  rpm
    Serial.print(idx + 1);      Serial.print('\t');   
    Serial.print(t_ms);         Serial.print('\t');  
    Serial.print(bit_val);      Serial.print('\t');  
    Serial.print(pwm_val);      Serial.print('\t');  
    Serial.print(voltage, 4);   Serial.print('\t');  
    Serial.print(count);        Serial.print('\t');  
    Serial.println(rpm, 2);                          
  }

  // 4) Deteksi akhir akuisisi (state FINISHED di-set oleh ISR)
  if (state == FINISHED) {
    Serial.println(F("# selesai"));
    lcd.clear(); lcd.print("Selesai");
    lcd.setCursor(0, 1); lcd.print("Tekan r ulang");
    state = IDLE;                     // siap untuk run berikutnya
  }
}
