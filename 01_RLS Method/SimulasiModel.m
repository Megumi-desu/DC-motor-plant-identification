% =========================================================================
% PROGRAM CROSS-VALIDATION MODEL ARX ORDE 3 (TEORI IDENTIFIKASI SISTEM)
% =========================================================================
clear; clc; close all;

% --- 1. MEMASUKKAN MODEL MATEMATIS HASIL RLS SEBELUMNYA ---
% Parameter Model ARX Orde 3 (Hasil Training)
a1 = -0.411497; a2 = -0.310053; a3 = -0.092319;
b1 = 1.968375;  b2 = 0.043931; b3 = -0.086591;
Ts = 0.05; % Waktu sampling 50 ms

% --- 2. MEMBACA DATA VALIDASI BARU (test_motor.xlsx) ---
nama_file_validasi = 'step_results_rev1_v2.xlsx';

try
    data_uji = readtable(nama_file_validasi);
    
    % Ekstraksi berdasarkan urutan: no, pwm_sensor, pwm_motor, rpm
    u_uji = data_uji{:, 3}; % Kolom 3 -> Input (PWM ke Motor)
    y_uji = data_uji{:, 6}; % Kolom 4 -> Output Aktual (RPM Motor)
    
    N = length(y_uji);
    fprintf('Data Validasi berhasil dimuat! Jumlah sampel uji: %d\n\n', N);
catch
    error('Gagal membaca file! Pastikan file %s ada di folder yang sama.', nama_file_validasi);
end

% --- 3. SIMULASI FREE-RUN (CROSS-VALIDATION) ---
% Secara teori, model harus bisa berjalan sendiri menggunakan riwayat 
% tebakannya sendiri (y_sim) tanpa disuapi data aktual terus-menerus.
y_sim = zeros(N, 1);
error_val = zeros(N, 1);

for k = 1:N
    % Memori Output Masa Lalu (Berdasarkan simulasi model)
    if k-1 < 1, y1 = 0; else, y1 = y_sim(k-1); end
    if k-2 < 1, y2 = 0; else, y2 = y_sim(k-2); end
    if k-3 < 1, y3 = 0; else, y3 = y_sim(k-3); end
    
    % Memori Input Masa Lalu (Berdasarkan data uji riil)
    if k-1 < 1, u1 = 0; else, u1 = u_uji(k-1); end
    if k-2 < 1, u2 = 0; else, u2 = u_uji(k-2); end
    if k-3 < 1, u3 = 0; else, u3 = u_uji(k-3); end
    
    % Perhitungan Prediksi Model ARX Orde 3
    y_sim(k) = -a1*y1 - a2*y2 - a3*y3 + b1*u1 + b2*u2 + b3*u3;
    
    % Hitung Residual (Galat Uji)
    error_val(k) = y_uji(k) - y_sim(k);
end

% --- 4. PERHITUNGAN AKURASI (BEST FIT) ---
rata_rata_y_uji = mean(y_uji);
best_fit_cv = (1 - (sum((y_uji - y_sim).^2) / sum((y_uji - rata_rata_y_uji).^2))) * 100;

fprintf('=========================================================\n');
fprintf('        HASIL CROSS-VALIDATION MODEL ARX ORDE 3          \n');
fprintf('=========================================================\n');
fprintf('Tingkat Akurasi (Best Fit) = %2.2f%%\n', best_fit_cv);
fprintf('=========================================================\n');

% --- 5. VISUALISASI GRAFIK 1: KEMAMPUAN TRACKING MODEL ---
figure('Name', 'Cross-Validation: Tracking Output');
t = (0:N-1) * Ts;

plot(t, y_uji, 'b-', 'LineWidth', 1.5); hold on;
plot(t, y_sim, 'r--', 'LineWidth', 1.5);
grid on;

title(['Cross-Validation: Output Uji vs Simulasi Model (Best Fit: ', num2str(best_fit_cv, '%2.2f'), '%)']);
xlabel('Waktu (Detik)'); ylabel('Kecepatan (RPM)');
legend('Kecepatan Asli (Data Uji Baru)', 'Tebakan Model ARX 3', 'Location', 'best');

% --- 6. VISUALISASI GRAFIK 2: ANALISIS STATISTIK RESIDUAL (UJI KELAYAKAN TEORI) ---
% Membuang galat di awal waktu transien (misal 10 sampel pertama) agar analisis statistik valid
error_analisis = error_val(10:end); 
u_analisis = u_uji(10:end);

figure('Name', 'Cross-Validation: Analisis Residual');
subplot(2,2,1); 
plot(error_analisis, 'k'); 
title('Residual Time-Series (e(k))'); grid on;

subplot(2,2,2); 
histogram(error_analisis, 30); 
title('Histogram Sebaran Galat'); grid on;

subplot(2,2,3); 
autocorr(error_analisis, 'NumLags', 25); 
title('Autocorrelation (Whiteness Test)'); grid on;

subplot(2,2,4); 
crosscorr(u_analisis, error_analisis, 'NumLags', 25); 
title('Cross-correlation (Input vs Galat)'); grid on;