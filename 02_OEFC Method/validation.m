%% =====================================================================
%  TAHAP 3 - Validasi Model OEFC (Tipe II)
%  Uji utama  : uncorrelation test (Landau Bab 6) pada data VALIDASI.
%  Pelengkap  : FIT & RMSE (validasi), FPE & AIC (estimasi).
%  Model disimulasikan dalam mode galat-keluaran murni (memakai yhat),
%  persis semangat OEFC, bukan prediksi satu-langkah.
%% =====================================================================

clear; clc; close all;

%% 1) Muat model & data
load('oefc_model_v3.mat');    % a_hat, b_hat, na, nb, Ts, modelOEFC
load('data_prep_v3.mat');     % dataEst, dataVal, ...

theta = [a_hat; b_hat];  

uEst = dataEst.InputData;  yEst = dataEst.OutputData;
uVal = dataVal.InputData;  yVal = dataVal.OutputData;

%% 2) Simulasi model (output-error murni) pada kedua himpunan data
% Keluaran model dihasilkan hanya dari input, memakai prediksinya sendiri
% di regresor. Inilah residu yang tepat untuk validasi metode galat-keluaran.
yhEst = simulate_oe(uEst, theta, na, nb);
yhVal = simulate_oe(uVal, theta, na, nb);

s    = max(na, nb) + 1;        
idxE = s:numel(yEst);
idxV = s:numel(yVal);

eEst = yEst(idxE) - yhEst(idxE); % residu pada data estimasi (utk FPE/AIC)
eVal = yVal(idxV) - yhVal(idxV); % residu pada data validasi (utk uji & FIT)
yhV  = yhVal(idxV);
M    = numel(idxV);

%% 3) UJI UNCORRELATION (validasi utama Tipe II)
% RN(i) = korelasi-silang ternormalisasi antara residu e(t) dan keluaran
% model tertunda yhat(t-i). Model LOLOS bila |RN(i)| <= 2.17/sqrt(N).
maxLag = 20;
Re0  = mean(eVal.^2);        
Ryh0 = mean(yhV.^2);         
RN   = zeros(maxLag, 1);
for i = 1:maxLag
    R_i   = sum( eVal(1+i:end) .* yhV(1:end-i) ) / M; 
    RN(i) = R_i / sqrt(Re0 * Ryh0);                   
end
bound = 2.17 / sqrt(M);        

nLolos = sum(abs(RN) <= bound);
fprintf('=== Uji Uncorrelation (data validasi, N = %d) ===\n', M);
fprintf('Ambang |RN(i)| <= 2.17/sqrt(N) = %.4f\n', bound);
for i = 1:min(8, maxLag)
    tanda = '(lolos)';
    if abs(RN(i)) > bound, tanda = '(LEWAT)'; end
    fprintf('  RN(%2d) = %+7.4f  %s\n', i, RN(i), tanda);
end
fprintf('Total lolos: %d dari %d lag.\n', nLolos, maxLag);

%% 4) FIT (%) & RMSE pada data validasi
RMSE = sqrt(mean(eVal.^2));
FIT  = 100 * (1 - norm(eVal) / norm(yVal(idxV) - mean(yVal(idxV))));
fprintf('\n=== Kecocokan pada data validasi ===\n');
fprintf('FIT  = %.2f %%\n', FIT);
fprintf('RMSE = %.2f rpm\n', RMSE);

%% 5) Akaike FPE & AIC (dihitung pada data estimasi)
d    = na + nb;                
Me   = numel(idxE);
Vest = mean(eEst.^2);        
FPE  = Vest * (Me + d) / (Me - d);
AIC  = Me * log(Vest) + 2*d;
fprintf('\n=== Kriteria informasi (data estimasi) ===\n');
fprintf('FPE = %.4f\n', FPE);
fprintf('AIC = %.4f\n', AIC);

%% 6) Tampilan
% (a) Uji uncorrelation
figure('Name','Uji Uncorrelation OEFC','Color','w');
stem(1:maxLag, RN, 'filled'); hold on;
yline( bound, 'r--', 'ambang +');
yline(-bound, 'r--', 'ambang -');
yline(0, 'k:'); grid on;
xlabel('Lag i'); ylabel('R_N(i)');
title('Uji uncorrelation: residu vs keluaran model tertunda');

% (b) Keluaran terukur vs simulasi model (data validasi)
figure('Name','Validasi: Terukur vs Model','Color','w');
tVal = idxV(:) * Ts;
plot(tVal, yVal(idxV), 'b', 'LineWidth', 1); hold on;
plot(tVal, yhVal(idxV), 'r--', 'LineWidth', 1); grid on;
xlabel('Waktu (detik)'); ylabel('\Delta kecepatan (rpm)');
legend('Terukur', 'Model OEFC', 'Location', 'best');
title(sprintf('Validasi simulasi (FIT = %.1f%%)', FIT));

%% --------------------------------------------------------------------
%  Simulasi model galat-keluaran (memakai yhat di regresor)
%% --------------------------------------------------------------------
function yh = simulate_oe(u, theta, na, nb)
    N  = numel(u);
    yh = zeros(N, 1);
    s  = max(na, nb) + 1;
    for t = s:N
        phiA = -yh(t-1:-1:t-na);     % [-yh(t-1); ...; -yh(t-na)]
        phiB =  u(t-1:-1:t-nb);      % [ u(t-1); ...;  u(t-nb)]
        phi  = [phiA; phiB];
        yh(t) = theta.' * phi;
    end
end