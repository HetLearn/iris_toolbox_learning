function p = nk3_targets_params()
%NK3_TARGETS_PARAMS  Calibration of Grimaud, Salle and Vermandel (2025), section 4.2, with inflation targeting.
%
%   The variances of the two shocks are 0.1 and 0.05: with these the model has the variances of the column
%   'Benchmark IT, RE model' of their Table 1.
p = struct();
p.bet = 0.99;
p.sig = 1;
p.kap = 0.05;
p.fpi = 1.5;
p.fy = 0.125;
p.omega = 1;
p.rho_g = 0.8;
p.rho_u = 0.5;
p.std_e_g = sqrt(0.1);
p.std_e_u = sqrt(0.05);
end
