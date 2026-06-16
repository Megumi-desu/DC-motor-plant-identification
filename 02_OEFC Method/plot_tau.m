clear; clc; close all;

Ts  = 0.030;                    % sampling time [s]
CPR = 72;                       % counts per revolution (36 lubang x 2)

%% 1) Muat data ------------------------------------------------------------
raw = readmatrix('test_motor.xlsx');       
raw = raw(~any(isnan(raw),2), :);       

t_ms = raw(:,1);
pwm  = raw(:,3);
rpm  = raw(:,4);

%% 2) Deteksi saat step (robust) ------------------------------------------
iEdge = find(diff(pwm) > 0, 1, 'first');  
if isempty(iEdge)
    % KASUS (b): PWM konstan -> step diasumsikan di sampel pertama
    t0 = t_ms(1);
    y0 = rpm(1);                      
    warning(['PWM konstan (%.0f). Diasumsikan step di sampel pertama, ' ...
             'baseline y0 = rpm(1) = %.1f.'], pwm(1), y0);
else
    % KASUS (a): ada baseline
    iStep = iEdge + 1;
    t0 = t_ms(iStep);
    y0 = mean(rpm(1:iEdge));         
end
t_rel = (t_ms - t0) / 1000;  

%% 3) Steady-state (rata-rata 0,5 s terakhir, redam kuantisasi) -----------
yss = mean(rpm(t_rel >= (t_rel(end) - 0.5)));

%% 4) Level 63,2% dan waktu tau (interpolasi) -----------------------------
y63 = y0 + 0.632*(yss - y0);

seg_t = t_rel(t_rel >= 0);
seg_y = rpm(t_rel >= 0);
k = find(seg_y >= y63, 1, 'first');
if isempty(k)
    error('rpm tidak pernah mencapai 63,2%% steady-state. Cek data.');
elseif k > 1
    tau = interp1([seg_y(k-1) seg_y(k)], [seg_t(k-1) seg_t(k)], y63);
else
    tau = seg_t(k);
end

%% 5) Plot ----------------------------------------------------------------
figure('Color','w'); hold on; grid on;
plot(t_rel, rpm, '-', 'LineWidth',1.2, 'Color',[0.20 0.40 0.80], ...
     'DisplayName','rpm terukur');

yline(yss, '--', sprintf('steady-state = %.1f rpm', yss), ...
      'Color',[0.45 0.45 0.45], 'LabelHorizontalAlignment','left');
yline(y63, '--r', sprintf('63.2%% = %.1f rpm', y63), ...
      'LabelHorizontalAlignment','left');
xline(tau, '--r');

plot(tau, y63, 'ro', 'MarkerFaceColor','r', 'HandleVisibility','off');
text(tau, y63, sprintf('  \\tau \\approx %.0f ms', tau*1000), ...
     'Color','r', 'VerticalAlignment','top', 'FontWeight','bold');

xlabel('Waktu sejak step (s)');
ylabel('Kecepatan (rpm)');
title('Respon Step Motor DC — Konstanta Waktu \tau (63,2%)');
legend('Location','southeast');

%% 6) Ringkasan + cross-check ---------------------------------------------
res = 60/Ts/CPR;         
fprintf('--------------------------------------------\n');
fprintf(' operating point PWM    = %6.0f\n', pwm(end));
fprintf(' tau (63,2%%)            = %6.0f ms\n', tau*1000);
fprintf(' settling 2%% (~4*tau)   = %6.0f ms\n', 4*tau*1000);
fprintf(' pole implied e^(-Ts/tau)= %6.3f  (bandingkan dgn pole model ~0.70-0.73)\n', exp(-Ts/tau));
fprintf(' steady-state           = %6.1f rpm  (= %.1f counts)\n', yss, yss/res);
fprintf(' resolusi kuantisasi    = %6.2f rpm/count  (sumber noise OUTPUT)\n', res);
fprintf('--------------------------------------------\n');