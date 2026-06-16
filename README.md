# DC Motor Parameter Identification using RLS (Orde-3 ARX) and OEFC (Orde-3 PAA) Methods

This project was developed for the Final Semester Exam (UAS) of the **Digital Control Systems and System Identification (SKDIS)** course. It contains a complete suite of **Arduino UNO** programs for real-time data acquisition and **MATLAB** scripts for recursive parameter estimation and model validation of a DC Motor system.

---

## 📌 Project Overview
This project implements black-box system identification on a physical DC Motor. System excitation is performed using a **PRBS (Pseudo-Random Binary Sequence)** signal to ensure all system dynamics modes are excited (*persistent excitation*). The parameters of an Orde-3 discrete transfer function model are identified and validated using two main approaches:
1. **Recursive Least Squares (RLS)** to estimate an **ARX Orde-3 Model**.
2. **Output Error with Fixed Compensated (OEFC)** using a manually coded **Parameter Adaptation Algorithm (PAA)** with an explicit Landau stability compensator.

---

## 🛠️ Hardware Specifications
* **Microcontroller:** Arduino UNO R3
* **Actuator:** DC Motor with L298N Driver (8-bit PWM speed control, 0-255)
* **Sensor:** Optical Encoder (36 holes)
  * *Reading mode:* Interrupt pin configured on `CHANGE` (detects both rising and falling edges) $\rightarrow$ **Counts Per Revolution (CPR) = 72**.
* **Sampling Time ($T_s$):** 30 ms ($0.030$ s) or 50 ms ($0.050$ s).
* **Display (Optional):** LCD Character 16x2 parallel.

---

## 📂 Repository Structure
The project files are organized into three main directories:

### 1. `Arduino UNO Program`
Contains the source sketches uploaded to the Arduino board for testing and data collection:
* **`Test_SKDIS_Motor_DC_v1` / `step_test_motor_dc`**: Performs a step response test by applying a constant PWM value (e.g., PWM = 150) to evaluate the system's physical time constant ($\tau$).
* **`prbs_akuisisi_motor_dc`**: Generates a PRBS excitation signal (sequence length $L = 255$, LFSR register $N = 8$) shifting between PWM 120 (low) and 180 (high) around a bias of 150. Data is printed to the Serial Monitor at every sample time $T_s$.
* **`prbs_akuisisi_motor_dc_timer`**: Serves the same function as the standard PRBS acquisition but utilizes an internal Arduino Timer Interrupt to guarantee a highly precise and deterministic sampling interval ($T_s$).

### 2. `01_RLS Method` (MATLAB)
Contains analysis scripts based on the Recursive Least Squares algorithm:
* **`SKDIS_RLS.m`**: Loads experimental data from Excel (`prbs_results_v2.xlsx`), recursively estimates the parameters of an ARX Orde-3 model, plots the evolution and convergence of the parameters ($a_1, a_2, a_3, b_1, b_2, b_3$), and performs residual analysis (autocorrelation of errors and cross-correlation between input and errors).
* **`SimulasiModel.m`**: Validates the identified ARX model against a separate testing dataset (`step_results_rev1_v2.xlsx`) via a free-run simulation (the model runs using only its own predicted output history).

### 3. `02_OEFC Method` (MATLAB)
Contains analysis scripts based on the Output Error method with Landau compensation:
* **`preprocessing.m`**: Loads raw Excel data, subtracts operating point offsets ($u_{\text{bar}}$ and $y_{\text{bar}}$) for data centering, packages data into a MATLAB `iddata` object, and splits it into estimation and validation subsets.
* **`OEFC_estimate.m`**: Implements a manual PAA recursive loop for Orde-3 Output Error estimation. It includes a Landau compensator filter $D(z^{-1})$ to ensure parameter estimation stability and compares manual estimates with MATLAB's built-in `oe()` function.
* **`validation.m`**: Evaluates model performance on validation data using Landau's uncorrelation tests ( Landau Chapter 6), and calculates standard fit metrics including **FIT (%)**, **RMSE**, **Akaike FPE**, and **AIC**.
* **`plot_tau.m`**: Evaluates the step response curve to graphically determine the system time constant ($\tau$) at the 63.2% steady-state level.
* **`pole_zero.m`**: Maps the poles and zeros of the estimated model onto the unit circle ($z$-plane) to verify system stability and transient behavior.

---

## 📈 Mathematical Modeling & Algorithms
The identified discrete model is represented by an Orde-3 transfer function:

$$G(z^{-1}) = \frac{B(z^{-1})}{A(z^{-1})} = \frac{b_1 z^{-1} + b_2 z^{-2} + b_3 z^{-3}}{1 + a_1 z^{-1} + a_2 z^{-2} + a_3 z^{-3}}$$

### 1. RLS Algorithm (ARX Model)
Uses a regressor vector consisting of historical measured input and output data:
$$\varphi(k) = [-y(k-1), -y(k-2), -y(k-3), u(k-1), u(k-2), u(k-3)]^T$$
Parameters are recursively updated using a forgetting factor $\lambda = 0.99$ to give more weight to recent data.

### 2. OEFC Algorithm (Output Error Model)
Uses a regressor vector consisting of historical input data and historical predicted model outputs (a-posteriori predictions):
$$\varphi(k) = [-\hat{y}(k-1), -\hat{y}(k-2), -\hat{y}(k-3), u(k-1), u(k-2), u(k-3)]^T$$
To ensure adaptation loop stability, the Landau adaptation error filter is defined as:
$$\nu_0(k) = \epsilon_0(k) + \sum_{i=1}^{n_D} d_i \epsilon(k-i)$$
where $n_D \le n_A - 1$. This compensator is activated if the output estimation error diverges.

---

## 🚀 How to Run the Experiments

### Step 1: Arduino Data Acquisition
1. Connect the Arduino UNO to your PC. Verify your hardware wiring (DC Motor, L298N, Optical Encoder) matches the pins defined in the sketches.
2. Open one of the sketches in the `Arduino UNO Program` folder (using `prbs_akuisisi_motor_dc_timer.ino` is recommended for precise timing).
3. Upload the sketch to your Arduino.
4. Open the Serial Monitor (baud rate 115200). Press `'r'` or `'R'` to initiate the test.
5. Copy the tab-separated log output from the Serial Monitor and save it as an Excel spreadsheet (`.xlsx`).

### Step 2: MATLAB Preprocessing & System Identification
1. Move the collected PRBS and step-response Excel files to your MATLAB workspace directory.
2. Open MATLAB and run `preprocessing.m` to center and split the data.
3. Run `SKDIS_RLS.m` to perform RLS parameter estimation and observe parameter convergence.
4. Run `OEFC_estimate.m` followed by `validation.m` to compute the Output Error model parameters and run Landau uncorrelation tests.
5. Run `pole_zero.m` to map the poles and zeros on the $z$-plane.

---

## 📊 Expected Validation Metrics
* **Parameter Convergence:** Parameter trajectories must settle to steady values as the recursive steps progress.
* **FIT Accuracy:** The percentage of fit (FIT index) of the model during free-run simulation against validation data should ideally exceed 70-80% for reliable model matching.
* **Residual Whiteness Test:** The autocorrelation coefficients of the prediction error should lay within the theoretical boundary of $2.17/\sqrt{N}$ to prove that the prediction error is white noise, indicating no system dynamics are left unmodeled.

---
*This project is submitted in fulfillment of the requirements for the Digital Control Systems and System Identification course.*
