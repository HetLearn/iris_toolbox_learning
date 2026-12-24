function p = guidance_params()
%GUIDANCE_PARAMS  Parameters of Evans, Gibbs and McGough (2025), section 6. The paper prints kappa = 0.2; its Figures 3 and 4 have
%                 kappa = 0.02 (and kappa/theta in footnote 25 has it as well).
p = struct();
p.xi = 0.99;
p.sig = 0.5;
p.kap = 0.02;
p.del = 0.1;
p.nu = 0.17564;         % the promise that is optimal under rational expectations, from the curves of Figure 3
p.rN = 0.01;
p.rS = -0.01;
p.fpi = 1.5;
p.std_e_S = 1;
p.std_e_F = 1;
end
