clear; clc; close all;

%% 1) Muat data PRBS (tanpa header -> pakai readmatrix, akses per kolom)
M = readmatrix('prbs_results_50ms_60to90.xlsx');
M = M(all(~isnan(M),2), :);            

u_raw = M(:,5);  
y_raw = M(:,7); 
Ts    = 0.05;      % waktu sampling (detik); 0.03; 0.05
N     = numel(u_raw);

fprintf('Jumlah sampel : %d\n', N);
fprintf('Durasi        : %.1f detik\n', (N-1)*Ts);

%% 2) (Opsional) buang transien awal
% n_trim = 0;
% u_raw = u_raw(n_trim+1:end);
% y_raw = y_raw(n_trim+1:end);
% N     = numel(u_raw);

%% 3) Pemusatan data (centering) di titik operasi
% Model linear hanya berlaku untuk sinyal KECIL di sekitar titik operasi,
% sehingga nilai rata-rata (titik operasi) wajib dikurangi dari u dan y.
u_bar = mean(u_raw);  
y_bar = mean(y_raw);   

u = u_raw - u_bar;     % input  terpusat
y = y_raw - y_bar;     % output terpusat

fprintf('\nTitik operasi input  (u_bar) : %.4f V\n', u_bar);
fprintf('Titik operasi output (y_bar) : %.2f rpm\n', y_bar);

%% 4) Bentuk objek iddata (memakai data TERPUSAT)
dataAll = iddata(y, u, Ts);
dataAll.InputName  = 'Tegangan';   dataAll.InputUnit  = 'V';
dataAll.OutputName = 'Kecepatan';  dataAll.OutputUnit = 'rpm';
dataAll.TimeUnit   = 'seconds';

%% 5) Bagi data: estimasi (periode-1) dan validasi (periode-2)
nHalf   = floor(N/2);
dataEst = dataAll(1:nHalf);        % untuk estimasi parameter OEFC
dataVal = dataAll(nHalf+1:end);    % untuk validasi

fprintf('\nSampel estimasi : %d\n', nHalf);
fprintf('Sampel validasi : %d\n', N - nHalf);

%% 6) Tampilan data untuk verifikasi
t = (0:N-1)' * Ts;

figure('Name','Data Mentah','Color','w');
subplot(2,1,1);
stairs(t, u_raw, 'LineWidth', 1); grid on;
ylabel('Tegangan (V)'); title('Input PRBS (mentah)');
subplot(2,1,2);
plot(t, y_raw, 'LineWidth', 1); grid on;
ylabel('Kecepatan (rpm)'); xlabel('Waktu (detik)');
title('Output kecepatan (mentah)');

figure('Name','Data Terpusat','Color','w');
subplot(2,1,1);
stairs(t, u, 'LineWidth', 1); grid on;
ylabel('\DeltaTegangan (V)'); title('Input PRBS (terpusat)');
subplot(2,1,2);
plot(t, y, 'LineWidth', 1); grid on;
ylabel('\DeltaKecepatan (rpm)'); xlabel('Waktu (detik)');
title('Output kecepatan (terpusat)');

figure('Name','iddata','Color','w');
plot(dataAll);

%% 7) Simpan untuk tahap berikutnya (estimasi OEFC)
save('data_prep_v3.mat', 'dataAll', 'dataEst', 'dataVal', ...
     'Ts', 'u_bar', 'y_bar');
fprintf('\nData siap. Tersimpan di data_prep_v3.mat\n');