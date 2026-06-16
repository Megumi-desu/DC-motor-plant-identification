clear; clc; close all;

%% 1) Muat data uji step & model
S = readmatrix('step_results_rev1_v2.xlsx'); 
t_ms    = S(:,2);
pwm     = S(:,3);
voltage = S(:,4);
rpm     = S(:,6);
t = t_ms / 1000;               

load('oefc_model_v3.mat');                % a_hat, b_hat, na, nb, Ts, modelOEFC
theta = [a_hat; b_hat];

%% 2) Baseline (rerata sebelum step) & deviasi input
idxStep = find(pwm > pwm(1), 1, 'first');  
preStep = 1:(idxStep-1);

v_base   = mean(voltage(preStep));   
rpm_base = mean(rpm(preStep));        

u_dev = voltage - v_base;           

%% 3) Simulasi respons MODEL (deviasi), lalu tambahkan baseline
% Model linear B/A memetakan deviasi input -> deviasi output, berlaku
% di sekitar titik operasi mana pun. Kita pakai model DISKRET (langsung
% hasil identifikasi), bukan kontinu, karena datanya pada grid 30 ms.
dY_model  = simulate_oe(u_dev, theta, na, nb);
rpm_model = dY_model + rpm_base;

%% 4) Plot perbandingan (gaya gambar rujukan)
figure('Name','Validasi Step: Plant vs Model','Color','w');
plot(t, rpm,       'b',   'LineWidth', 1.3); hold on;
plot(t, rpm_model, 'r--', 'LineWidth', 1.3); grid on;
xlabel('Waktu (detik)'); ylabel('Kecepatan (rpm)');
legend('Output pengukuran (plant)','Output model OEFC','Location','southeast');
title('Perbandingan respons step: plant vs model OEFC');

%% 5) Metrik kecocokan pada bagian transien (sesudah step)
seg  = idxStep:numel(rpm);
RMSE = sqrt(mean( (rpm(seg)-rpm_model(seg)).^2 ));
FIT  = 100*(1 - norm(rpm(seg)-rpm_model(seg)) / norm(rpm(seg)-mean(rpm(seg))));
fprintf('=== Respons step (Plant vs Model) ===\n');
fprintf('Baseline : %.0f rpm pada %.2f V\n', rpm_base, v_base);
fprintf('FIT      : %.1f %%\n', FIT);
fprintf('RMSE     : %.1f rpm\n', RMSE);

%% --------------------------------------------------------------------
function yh = simulate_oe(u, theta, na, nb)
    N = numel(u); yh = zeros(N,1);
    s = max(na,nb) + 1;
    for k = s:N
        phi   = [ -yh(k-1:-1:k-na); u(k-1:-1:k-nb) ];
        yh(k) = theta.' * phi;
    end
end





% %% =====================================================================
% %  TAHAP 4 (revisi) - Validasi Respons Step: Plant vs Model OEFC
% %  Karena step 0->180 keluar dari rentang identifikasi (120-180) dan
% %  menyeberangi zona mati, kita PISAHKAN dua pertanyaan:
% %    Panel atas  : respons MUTLAK -> selisih level = efek zona mati.
% %    Panel bawah : respons TERNORMALISASI -> uji apakah DINAMIKA cocok.
% %  Model yang dipakai tetap model DISKRET B/A hasil identifikasi.
% %
% %  Kolom berkas uji step: 1=no 2=t_ms 3=pwm 4=voltage 5=pulses 6=rpm
% %% =====================================================================
% 
% clear; clc; close all;
% 
% %% 1) Muat data uji step & model
% % Test yang PWM 120 to 180
% S = readmatrix('step_results_rev1_v1.xlsx');   % sesuaikan nama berkas Anda
% t_ms = S(:,2); pwm = S(:,3); voltage = S(:,4); rpm = S(:,6);
% t = t_ms / 1000;
% 
% load('oefc_model_v3.mat');                % a_hat, b_hat, na, nb, Ts
% theta = [a_hat; b_hat];
% 
% %% 2) Baseline & simulasi model
% idxStep = find(pwm > pwm(1), 1, 'first');
% preStep = 1:(idxStep-1);
% v_base   = mean(voltage(preStep));
% rpm_base = mean(rpm(preStep));
% u_dev    = voltage - v_base;
% 
% dY_model  = simulate_oe(u_dev, theta, na, nb);
% rpm_model = dY_model + rpm_base;
% 
% %% 3) Nilai akhir (rerata 20 sampel terakhir) & normalisasi
% ssMeas  = mean(rpm(end-19:end));
% ssModel = mean(rpm_model(end-19:end));
% 
% nMeas  = (rpm       - rpm_base) / (ssMeas  - rpm_base);   % -> 0..1
% nModel = (rpm_model - rpm_base) / (ssModel - rpm_base);
% 
% %% 4) Plot dua panel
% figure('Name','Validasi Step OEFC (revisi)','Color','w');
% 
% subplot(2,1,1);
% plot(t, rpm, 'b', 'LineWidth', 1.3); hold on;
% plot(t, rpm_model, 'r--', 'LineWidth', 1.3); grid on;
% ylabel('Kecepatan (rpm)');
% legend('Plant','Model OEFC','Location','southeast');
% title(sprintf('MUTLAK: level beda akibat zona mati (plant %.0f vs model %.0f rpm)', ...
%               ssMeas, ssModel));
% 
% subplot(2,1,2);
% plot(t, nMeas, 'b', 'LineWidth', 1.3); hold on;
% plot(t, nModel, 'r--', 'LineWidth', 1.3);
% yline(1, 'k:'); yline(0.632, 'k:'); grid on;
% xlabel('Waktu (detik)'); ylabel('Respons ternormalisasi');
% legend('Plant','Model OEFC','Location','southeast');
% title('TERNORMALISASI: bentuk & konstanta waktu (uji dinamika)');
% 
% %% 5) Konstanta waktu (waktu mencapai 63.2% nilai akhir, sejak step)
% tau_meas  = tau63(t, nMeas,  idxStep);
% tau_model = tau63(t, nModel, idxStep);
% 
% fprintf('=== Uji dinamika (ternormalisasi) ===\n');
% fprintf('Konstanta waktu ~63%%: plant ~%.0f ms, model ~%.0f ms\n', ...
%         tau_meas*1000, tau_model*1000);
% fprintf('Kenaikan tampak: plant %.0f rpm, model %.0f rpm\n', ...
%         ssMeas-rpm_base, ssModel-rpm_base);
% fprintf('Selisih level = efek zona mati (step keluar rentang 120-180).\n');
% 
% %% --------------------------------------------------------------------
% function yh = simulate_oe(u, theta, na, nb)
%     N = numel(u); yh = zeros(N,1); s = max(na,nb)+1;
%     for k = s:N
%         phi = [ -yh(k-1:-1:k-na); u(k-1:-1:k-nb) ];
%         yh(k) = theta.' * phi;
%     end
% end
% 
% function tau = tau63(t, yn, idxStep)
%     k = find(yn(idxStep:end) >= 0.632, 1, 'first');
%     if isempty(k), tau = NaN; else, tau = t(idxStep-1+k) - t(idxStep-1); end
% end