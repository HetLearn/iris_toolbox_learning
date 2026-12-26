function cfg = br28_social_learning()
%BR28_SOCIAL_LEARNING  BR portfolio 28: AR(1) learners who learn from each other (Arifovic, Bullard and Kostyshyna 2013).
%
%   cfg = br28_social_learning()
%
%   As a1_learn, with rule 28 of the portfolio (docs/USER_GUIDE.md section 7.7):
%   every AR(1) learner has coefficients of its own. In every quarter the learners receive news that changes
%   the coefficients, meet in pairs and keep those of the two that would have forecast inflation better in the past.
%   The model uses their average forecast.
%   Values of beliefs.social: the defaults, for very many learners. The share who receive news (0.3) and the memory (0.8)
%   are those of Grimaud, Salle and Vermandel (2025). The size of the news (0.3) is in standard deviations of the forecast
%   errors; theirs is 0.3 percent in the units of their model (beliefs.social.unit = 'model').
%   The gain options are not used. Writes compare_a1_learn.csv and compare_a1_re.csv.

cfg = a1_learn();
cfg.id = 'br28_social_learning';
cfg.title = 'BR 28: social learning';
cfg.description = 'As a1_learn, with AR(1) learners who receive news and copy the coefficients of better forecasters.';
cfg.beliefs.update = 'social';
cfg.compare_with = {'a1_learn', 'a1_re'};
end
