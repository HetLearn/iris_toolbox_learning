function p = asset_market_params()
%ASSET_MARKET_PARAMS  Parameters of the asset market of Anufriev and Hommes (2012), p. 261; the dividend process is made up.
p = struct();
p.rint = 0.05;
p.ybar = 3;
p.rho_d = 0.5;
p.std_e_p = 0.5;
p.std_e_d = 0.1;
p.std_e_n = 0.1;
end
