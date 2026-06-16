clear; clc; close all;

load('oefc_model.mat');  

% Susun polinomial (positif pangkat z):
%   A(z) = z^3 + a1 z^2 + a2 z + a3   -> roots([1 a1 a2 a3])
%   B(z) = b1 z^2 + b2 z + b3         -> roots([b1 b2 b3])
A_poly = [1, a_hat.'];   
B_poly = b_hat.';         

p = roots(A_poly);      
z = roots(B_poly);      

%% Tampilkan pole dengan magnitudo & tafsir kestabilan
fprintf('=== POLE (akar A: menentukan dinamika & kestabilan) ===\n');
for k = 1:numel(p)
    mag = abs(p(k));
    if abs(imag(p(k))) < 1e-6
        fprintf('  p%d = %+7.4f            |p| = %.4f', k, real(p(k)), mag);
    else
        fprintf('  p%d = %+7.4f %+7.4fi  |p| = %.4f', k, real(p(k)), imag(p(k)), mag);
    end
    if mag < 1, fprintf('   (stabil)\n'); else, fprintf('   (TAK stabil)\n'); end
end

%% Tampilkan zero
fprintf('\n=== ZERO (akar B: membentuk transien) ===\n');
for k = 1:numel(z)
    mag = abs(z(k));
    if abs(imag(z(k))) < 1e-6
        fprintf('  z%d = %+7.4f            |z| = %.4f\n', k, real(z(k)), mag);
    else
        fprintf('  z%d = %+7.4f %+7.4fi  |z| = %.4f\n', k, real(z(k)), imag(z(k)), mag);
    end
end

%% Pole dominan (real positif terbesar) -> konstanta waktu fisik
realpos = p(abs(imag(p)) < 1e-6 & real(p) > 0);
pdom = max(realpos);
tau  = -Ts / log(pdom);
fprintf('\nPole dominan (fisik) = %.4f  ->  tau = %.0f ms\n', pdom, tau*1000);

%% Peta pole-zero dengan lingkaran satuan
figure('Color','w','Name','Peta Pole-Zero OEFC');
th = linspace(0, 2*pi, 400);
plot(cos(th), sin(th), 'k--', 'LineWidth', 0.8); hold on;   
plot([-1.2 1.2], [0 0], 'k:', [0 0], [-1.2 1.2], 'k:');    
hp = plot(real(p), imag(p), 'bx', 'MarkerSize', 13, 'LineWidth', 2); 
hz = plot(real(z), imag(z), 'ro', 'MarkerSize', 11, 'LineWidth', 2); 
axis equal; grid on; xlim([-1.2 1.2]); ylim([-1.2 1.2]);
xlabel('Bagian real, Re(z)'); ylabel('Bagian imajiner, Im(z)');
title('Peta pole (x) dan zero (o) model OEFC');
legend([hp hz], {'Pole','Zero'}, 'Location', 'best');

% Alternatif satu-baris bawaan MATLAB:
% figure; pzmap(modelOEFC); grid on;