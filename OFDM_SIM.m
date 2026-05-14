%% OFDM_End_to_End_Simulation.m
clear; clc; close all;

disp('======================================================');
disp('   OFDM 端到端模擬: TX發射 -> 通道衰減 -> RX解調還原');
disp('======================================================');

% ========================================================
% 1. 系統參數設定
% ========================================================
fspace = 20e3;          % 子載波間隔 20kHz
fs = 16 * fspace;       % 取樣頻率 320kHz (滿足奈奎斯特，且為 fspace 整數倍)
num_symbols = 10;       % 模擬 10 個 OFDM 符號長度 (提高 FFT 頻譜解析度)
T_total = num_symbols / fspace; 
t = 0 : 1/fs : T_total - 1/fs; 
N = length(t);          % 總取樣點數

% ========================================================
% 2. TX: 發射端 (準備與調變)
% ========================================================
% 原始複數符號與實數轉換 (您的原始資料)
symbols = [0.5+0.5i, -1+0.5i, -0.75-1i, 0.25-0.75i];
am_tx = abs(symbols).^2; % 理論值應為: [0.5, 1.25, 1.5625, 0.625]

% 計算第 5 個強載波 (Pilot)
am5_tx = (sum(am_tx) / 2) + 1;

fprintf('\n[TX 端] 準備發射的真實振幅:\n');
fprintf('am1~am4 : [%.4f, %.4f, %.4f, %.4f]\n', am_tx);
fprintf('am5(強載波): %.4f\n', am5_tx);

% 生成基頻 OFDM 複數波形
OFDM_tx = am_tx(1) * exp(1i * 2*pi * fspace * 1 * t) + ...
          am_tx(2) * exp(1i * 2*pi * fspace * 2 * t) + ...
          am_tx(3) * exp(1i * 2*pi * fspace * 3 * t) + ...
          am_tx(4) * exp(1i * 2*pi * fspace * 4 * t) + ...
          am5_tx   * exp(1i * 2*pi * fspace * 5 * t);

% ========================================================
% 3. Channel: 模擬真實空氣與硬體 (衰減與雜訊)
% ========================================================
% 假設空氣傳輸與硬體增益造成了一個未知的衰減比例 k (接收端不知道這個數字)
true_k = 0.35; 
noise_level = 0.01; % 微量環境雜訊

% 接收端實際收到的波形
rx_signal = (OFDM_tx * true_k) + noise_level * (randn(size(t)) + 1i*randn(size(t)));

% ========================================================
% 4. RX: 接收端 (FFT 解調)
% ========================================================
% 執行快速傅立葉轉換 (FFT) 並正規化
Y = fft(rx_signal) / N;
freq = (0:N-1) * (fs/N);

% 在頻譜上精準抓取 5 個子載波頻率位置的能量(振幅)
idx1 = find(abs(freq - 1*fspace) < 1);
idx2 = find(abs(freq - 2*fspace) < 1);
idx3 = find(abs(freq - 3*fspace) < 1);
idx4 = find(abs(freq - 4*fspace) < 1);
idx5 = find(abs(freq - 5*fspace) < 1);

rx_raw = zeros(1, 5);
rx_raw(1) = abs(Y(idx1));
rx_raw(2) = abs(Y(idx2));
rx_raw(3) = abs(Y(idx3));
rx_raw(4) = abs(Y(idx4));
rx_raw(5) = abs(Y(idx5)); % 這是包含未知衰減的強載波能量

fprintf('\n[RX 端] FFT 提取出的未校正振幅 (受通道衰減影響):\n');
fprintf('rx_raw 1~4 : [%.4f, %.4f, %.4f, %.4f]\n', rx_raw(1:4));
fprintf('rx_raw 5   : %.4f\n', rx_raw(5));

% ========================================================
% 5. 核心演算法: 比例校正與還原 (Equalization)
% ========================================================
% 代數把戲：估計未知的衰減比例 k
% 公式推導: k_est = rx_raw_5 - sum(rx_raw_1~4)/2
k_est = rx_raw(5) - (sum(rx_raw(1:4)) / 2);

% 將前四個載波除以估計出來的比例尺，完成還原！
am_recovered = rx_raw(1:4) / k_est;

fprintf('\n[解調結果] 演算法估計的衰減比例 k: %.4f (真實設定為: %.4f)\n', k_est, true_k);
fprintf('成功還原的 am1~am4 : [%.4f, %.4f, %.4f, %.4f]\n', am_recovered);

% 繪圖驗證頻譜
figure('Name', 'RX FFT Spectrum', 'Color', 'w');
plot(freq(1:N/2)/1e3, abs(Y(1:N/2)), 'b', 'LineWidth', 1.5);
hold on;
plot([1, 2, 3, 4, 5]*20, rx_raw, 'ro', 'MarkerSize', 8, 'LineWidth', 2);
xlim([0, 150]);
title('RX 接收端頻譜 (FFT) 與提取的子載波');
xlabel('頻率 (kHz)'); ylabel('振幅 (Magnitude)');
legend('FFT 頻譜', '提取的子載波特徵');
grid on;