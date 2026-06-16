clear; clc; close all;

%% 1) Muat data & model
S = readmatrix('step_results_rev1_v2.xlsx');  
t_ms = S(:,2); pwm = S(:,3); voltage = S(:,4); rpm = S(:,6);
t = t_ms / 1000;

load('oefc_model_v3.mat');                % a_hat, b_hat, na, nb, Ts
theta = [a_hat; b_hat];

%% 2) Baseline & simulasi model
idxStep = find(pwm > pwm(1), 1, 'first');
preStep = 1:(idxStep-1);
v_base   = mean(voltage(preStep));
rpm_base = mean(rpm(preStep));
u_dev    = voltage - v_base;

dY_model  = simulate_oe(u_dev, theta, na, nb);
rpm_model = dY_model + rpm_base;

seg = idxStep:numel(rpm);              % bagian transien + tunak (sesudah step)
e   = rpm(seg) - rpm_model(seg);       % residu

%% 3) Nilai tunak (rerata 20 sampel terakhir)
ss_meas  = mean(rpm(end-19:end));
ss_model = mean(rpm_model(end-19:end));
dPlant   = ss_meas  - rpm_base;      
dModel   = ss_model - rpm_base;      

%% 4) Kumpulan metrik
RMSE = sqrt(mean(e.^2));
FIT  = 100 * (1 - norm(e) / norm(rpm(seg) - mean(rpm(seg))));   % NRMSE
gain_err_pct = abs(dModel - dPlant) / abs(dPlant) * 100;        % galat penguatan/tunak
agree_pct    = 100 * (1 - RMSE / abs(dPlant));                  % RMSE thd amplitudo
r  = corr(rpm(seg), rpm_model(seg));                            % koef korelasi
R2 = 1 - sum(e.^2) / sum((rpm(seg) - mean(rpm(seg))).^2);       % koef determinasi

%% 5) Cetak ringkas
fprintf('=== Respons step: metrik lengkap (Plant vs Model) ===\n');
fprintf('Baseline        : %.0f rpm @ %.2f V\n', rpm_base, v_base);
fprintf('Tunak plant     : %.0f rpm   (kenaikan %.0f rpm)\n', ss_meas,  dPlant);
fprintf('Tunak model     : %.0f rpm   (kenaikan %.0f rpm)\n', ss_model, dModel);
fprintf('--------------------------------------------\n');
fprintf('RMSE            : %.1f rpm\n', RMSE);
fprintf('FIT (NRMSE)     : %.1f %%   (ketat utk data datar)\n', FIT);
fprintf('Galat penguatan : %.1f %%   (level akhir model vs plant)\n', gain_err_pct);
fprintf('Kesesuaian      : %.1f %%   (RMSE thd amplitudo respons)\n', agree_pct);
fprintf('Korelasi r      : %.4f\n', r);
fprintf('R^2             : %.4f\n', R2);

%% 6) Plot perbandingan
figure('Name','Validasi Step OEFC','Color','w');
plot(t, rpm,       'b',   'LineWidth', 1.3); hold on;
plot(t, rpm_model, 'r--', 'LineWidth', 1.3); grid on;
xlabel('Waktu (detik)'); ylabel('Kecepatan (rpm)');
legend('Output pengukuran (plant)','Output model OEFC','Location','southeast');
title('Perbandingan respons step: plant vs model OEFC (120 \rightarrow 180)');

%% --------------------------------------------------------------------
function yh = simulate_oe(u, theta, na, nb)
    N = numel(u); yh = zeros(N,1); s = max(na,nb)+1;
    for k = s:N
        phi = [ -yh(k-1:-1:k-na); u(k-1:-1:k-nb) ];
        yh(k) = theta.' * phi;
    end
end