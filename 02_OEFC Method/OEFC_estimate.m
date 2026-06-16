%% =====================================================================
%  TAHAP 2 - Estimasi Parameter OEFC (Jalur Kedua: PAA manual)
%  Mengimplementasikan Parameter Adaptation Algorithm (Pers. 5.5.1-5.5.3)
%  dengan vektor regresor OEFC berbasis prediksi y-topi (Tabel 5.2, OEFC),
%  termasuk langkah kompensator (Pers. 6.3.22-6.3.23) secara eksplisit.
%  Plant orde-3: nA = 3, nB = 3.
%% =====================================================================

clear; clc; close all;

%% 1) Muat data hasil Tahap 1
load('data_prep_v3.mat');     % dataEst, dataVal, Ts, u_bar, y_bar, dataAll

u = dataEst.InputData;     % input  terpusat (data estimasi)
y = dataEst.OutputData;    % output terpusat (data estimasi)
Nest = numel(y);

%% 2) Struktur model
na = 3;                    % orde A
nb = 3;                    % orde B
nTheta = na + nb;         

%% 3) Kompensator (Pers. 6.3.22-6.3.23)
nD = 0;                    % derajat kompensator (0 = tanpa kompensator; syarat nD <= nA-1)
dD = zeros(nD, 1);         
% Mulai SELALU tanpa kompensator (nD = 0). Bila galat prediksi divergen,
% naikkan nD (maks. nA-1 = 2) dan isi dD dengan koefisien yang sesuai.

%% 4) Inisialisasi PAA
theta   = zeros(nTheta, 1);    
F       = 1000 * eye(nTheta);  % adaptation gain awal
lambda1 = 1;                   % decreasing gain
lambda2 = 1;

yhat       = zeros(Nest, 1);       % prediksi a-posteriori
eps_post   = zeros(Nest, 1);       % galat prediksi a-posteriori
eps_apri   = zeros(Nest, 1);       % galat prediksi a-priori
theta_hist = zeros(Nest, nTheta);  % rekam evolusi parameter

start = max([na, nb, nD]) + 1;    

%% 5) Loop rekursif OEFC -- inti metode (8 langkah)
for t = start:Nest
    % --- Langkah 1: vektor regresor OEFC ---
    phi = [ -yhat(t-1); -yhat(t-2); -yhat(t-3); ...
             u(t-1);     u(t-2);     u(t-3)    ];

    % --- Langkah 2: prediksi a-priori (Pers. 6.3.17) ---
    yhat_apriori = theta.' * phi;

    % --- Langkah 3: galat prediksi a-priori (Pers. 6.3.21) ---
    eps_o = y(t) - yhat_apriori;

    % --- Langkah 8 (KOMPENSATOR): adaptation error a-priori (Pers. 6.3.23) ---
    %     nu_o = eps_o + sum_{i=1}^{nD} d_i * eps_post(t-i)
    %     Ditempatkan di sini karena hasilnya (nu_o) yang masuk ke PAA.
    %     Pada nD = 0, loop di bawah tidak berjalan, sehingga nu_o = eps_o
    nu_o = eps_o;
    for i = 1:nD
        nu_o = nu_o + dD(i) * eps_post(t-i);
    end

    % --- Langkah 4: adaptation error a-posteriori (Pers. 5.5.3) ---
    nu = nu_o / (1 + phi.' * F * phi);

    % --- Langkah 5: pembaruan parameter (Pers. 5.5.1, memakai nu) ---
    theta = theta + F * phi * nu;

    % --- Langkah 6: pembaruan adaptation gain (Pers. 5.5.2, inversion lemma) ---
    F = (F - (F*phi)*(phi.'*F) / (lambda1/lambda2 + phi.'*F*phi)) / lambda1;

    % --- Langkah 7: prediksi a-posteriori (Pers. 6.3.19)
    yhat(t) = theta.' * phi;

    % --- Galat prediksi a-posteriori (disimpan utk kompensator Langkah 8) ---
    eps_post(t) = y(t) - yhat(t);

    % --- Rekam untuk analisis ---
    eps_apri(t)     = eps_o;
    theta_hist(t,:) = theta.';
end

%% 6) Parameter akhir
a_hat = theta(1:na);
b_hat = theta(na+1:end);

fprintf('=== Parameter OEFC (kode manual) ===\n');
fprintf('a1 = %+.4f   a2 = %+.4f   a3 = %+.4f\n', a_hat);
fprintf('b1 = %+.4f   b2 = %+.4f   b3 = %+.4f\n', b_hat);

A_poly = [1, a_hat.'];        % [1 a1 a2 a3]
B_poly = [0, b_hat.'];        % [0 b1 b2 b3]
modelOEFC = idpoly(1, B_poly, 1, 1, A_poly, 'Ts', Ts);

%% 7) Periksa silang dengan fungsi bawaan (batch OE sebagai acuan teruji)
mOE = oe(dataEst, [nb na 1]); 
fprintf('\n=== Pembanding oe() bawaan MATLAB ===\n');
fprintf('a (=F): %+.4f   %+.4f   %+.4f\n', mOE.F(2:end));
fprintf('b (=B): %+.4f   %+.4f   %+.4f\n', mOE.B(2:end));
fprintf('(Koefisien manual seharusnya berdekatan dgn pembanding ini.)\n');

%% 8) Tampilan konvergensi parameter & galat prediksi
tEst = (1:Nest).' * Ts;

figure('Name','Konvergensi Parameter OEFC','Color','w');
subplot(2,1,1);
plot(tEst, theta_hist(:,1:na), 'LineWidth', 1); grid on;
ylabel('a_i'); legend('a_1','a_2','a_3','Location','best');
title('Konvergensi koefisien A');
subplot(2,1,2);
plot(tEst, theta_hist(:,na+1:end), 'LineWidth', 1); grid on;
ylabel('b_i'); xlabel('Waktu (detik)'); legend('b_1','b_2','b_3','Location','best');
title('Konvergensi koefisien B');

figure('Name','Galat Prediksi OEFC','Color','w');
plot(tEst, eps_apri, 'LineWidth', 1); grid on;
xlabel('Waktu (detik)'); ylabel('\epsilon^o(t)');
title('Galat prediksi a-priori OEFC (data estimasi)');

%% 9) Simpan untuk Tahap 3 (validasi)
save('oefc_model_v3.mat', 'modelOEFC', 'a_hat', 'b_hat', 'theta_hist', ...
     'na', 'nb', 'Ts');
fprintf('\nModel OEFC tersimpan di oefc_model_v3.mat\n');