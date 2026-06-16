% =========================================================================
% SKRIP UTAMA: IDENTIFIKASI RLS MODEL ARX ORDE 3 (7 KOLOM EXCEL)
% =========================================================================
clear; clc; close all;

% --- 1. MEMBACA DATA LANGSUNG DARI EXCEL ---
nama_file = 'prbs_results_v2.xlsx';

fprintf('Sedang membaca file %s...\n', nama_file);

try
    data_excel = readtable(nama_file);
    
    % PENYESUAIAN INDEKS KOLOM BARU (7 KOLOM):
    u = data_excel{:, 4}; % Kolom 4 (D) -> Sinyal Input PRBS (60 ke 90)
    y = data_excel{:, 7}; % Kolom 7 (G) -> Sinyal Output Kecepatan (RPM)
    
    fprintf('Data berhasil dimuat! Jumlah sampel: %d\n\n', length(y));
catch
    error(['Gagal membaca file! Pastikan file "%s" sudah diletakkan ' ...
           'di folder yang sama dengan skrip MATLAB ini.'], nama_file);
end

N = length(y);          

% --- 2. PERSIAPAN ALGORITMA RLS ---
n = 6;                  
theta = zeros(n, 1);    
P = 1000 * eye(n);      
lambda = 0.99;          

y_hat = zeros(N, 1);
error_vec = zeros(N, 1);
theta_history = zeros(n, N);

% --- 3. LOOP ALGORITMA RLS ---
for k = 4:N
    % Menyusun memori masa lalu (Lag 1 sampai 3)
    phi_k = [-y(k-1); -y(k-2); -y(k-3); u(k-1); u(k-2); u(k-3)];
    
    % Membuat tebakan (y_hat)
    y_hat(k) = phi_k' * theta; 
    
    % Menyadari kesalahan (Error)
    y_k = y(k);                       
    error_vec(k) = y_k - y_hat(k);    
    
    % Memperbaiki diri (Update Parameter)
    K = (P * phi_k) / (lambda + phi_k' * P * phi_k);
    theta = theta + K * error_vec(k);
    P = (1 / lambda) * (P - K * phi_k' * P);
    
    % Menyimpan nilai untuk grafik evolusi
    theta_history(:, k) = theta;
end

% --- 4. TAMPILKAN RINGKASAN HASIL PARAMETER ---
fprintf('=== HASIL IDENTIFIKASI RLS ARX ORDE 3 ===\n');
fprintf('Koefisien Polinomial Denominator (a):\n');
fprintf('a1 = %f\na2 = %f\na3 = %f\n\n', theta(1), theta(2), theta(3));
fprintf('Koefisien Polinomial Numerator (b):\n');
fprintf('b1 = %f\nb2 = %f\nb3 = %f\n', theta(4), theta(5), theta(6));
fprintf('---------------------------------------------------------\n');

% Menghitung tingkat akurasi (Best Fit)
rata_rata_y = mean(y(4:end));
best_fit = (1 - (sum((y(4:end) - y_hat(4:end)).^2) / sum((y(4:end) - rata_rata_y).^2))) * 100;
fprintf('Nilai Akurasi Model (Best Fit) = %2.2f%%\n', best_fit);
fprintf('=========================================================\n');

% --- 5. VISUALISASI GRAFIK UTAMA ---
figure('Name', 'Hasil Validasi RLS Orde 3');

subplot(2,1,1);
plot(theta_history(:, 4:end)', 'LineWidth', 1.5);
title('Evolusi Parameter Menuju Stabil (Konvergen)');
xlabel('Waktu (Sampel)'); ylabel('Nilai Parameter');
legend('a1', 'a2', 'a3', 'b1', 'b2', 'b3', 'Location', 'best');
grid on;

subplot(2,1,2);
plot(y(4:end), 'b', 'LineWidth', 1.5); hold on;
plot(y_hat(4:end), 'r--', 'LineWidth', 1.5);
title(['Perbandingan Output Aktual vs Model RLS (Best Fit: ', num2str(best_fit, '%2.2f'), '%)']);
xlabel('Waktu (Sampel)'); ylabel('Kecepatan (RPM)');
legend('Data Asli Excel', 'Tebakan RLS', 'Location', 'best');
grid on;

% --- 6. GRAFIK ANALISIS RESIDUAL ---
error_validasi = error_vec(10:end); 
u_validasi = u(10:end);

figure('Name', 'Analisis Statistik Kualitas Residual');
subplot(2,2,1); plot(error_validasi, 'k'); title('Residual Time-Series (e(k))'); grid on;
subplot(2,2,2); histogram(error_validasi, 30); title('Histogram Residual'); grid on;
subplot(2,2,3); autocorr(error_validasi, 'NumLags', 25); title('Uji Autokorelasi Galat'); grid on;
subplot(2,2,4); crosscorr(u_validasi, error_validasi, 'NumLags', 25); title('Uji Korelasi Silang'); grid on;