# =============================================================================
# Vitamine C des tomates et salades : coopérative de maraîchers vs supermarchés
# Objectif : comparer la vitamine C totale (AA + DHA) selon le circuit (coopérative
#            « Maraîchers en Condroz » vs supermarchés) et le mode de production
#            (bio vs conventionnel), séparément pour la salade et la tomate.
# Auteur·rices d'origine : Nicolas Biot (script Paper_vitC_2026.R, dépôt GitHub
#            biotnicolas/paper_vitC_2026), d'après le mémoire d'Oriane Dallemagne (2026).
# Article  : Biot N, Dallemagne R, Dierge E, Dendoncker N, Lobet G (2026). PLoS One
#            21(12): e0351599. https://doi.org/10.1371/journal.pone.0351599
# Adaptation PEPA Lab (fiche, 2026-12-11) : même modèle et mêmes exclusions que le
#            script original, limité à la vitamine C totale ; lecture de ../donnees.csv.
#            Les modèles « acide ascorbique seul » (S6, S10-S12) ne sont pas repris.
# Entrées  : ../donnees.csv
# Sorties  : figure_principale.png, moyennes_estimees.csv, comparaisons.csv
# Packages : readr, dplyr, ggplot2, lme4, lmerTest, emmeans, pbkrtest (testé avec R 4.3)
# =============================================================================

# 0. Packages -----------------------------------------------------------------
suppressPackageStartupMessages({
  library(readr); library(dplyr); library(ggplot2)
  library(lme4); library(lmerTest); library(emmeans)
})

# 1. Import -------------------------------------------------------------------
d <- read_csv("../donnees.csv", show_col_types = FALSE)

# 2. Préparation --------------------------------------------------------------
# On garde la vitamine C totale (dosage avec réduction au DTT) et on retire les
# lignes que le script original exclut (colonne flag non vide : lot cœur-de-bœuf
# en double au lieu L02, semaine 2).
vc <- d |>
  filter(mesure == "Vitamine C totale", is.na(flag)) |>
  mutate(circuit = factor(circuit, levels = c("Coopérative (circuit court)", "Supermarché (circuit long)")),
         production = factor(production, levels = c("Bio", "Conventionnel")),
         semaine = factor(semaine),
         lot = paste(lieu, semaine),          # lot = lieu x semaine
         log_vc = log(vitamine_c))
print(count(vc, legume))                       # attendu : 66 salades, 78 tomates

# 3. Descriptif ---------------------------------------------------------------
desc <- vc |> group_by(legume, circuit, production) |>
  summarise(n = n(), moyenne = mean(vitamine_c), mediane = median(vitamine_c), .groups = "drop")
print(desc)

# 4. Modèles ------------------------------------------------------------------
# Modèle mixte sur log(vitamine C) :
# - effets fixes : circuit x production + semaine ;
# - effets aléatoires : lieu (plusieurs lots par lieu) et lot (les 3 échantillons
#   composites d'un même lieu et d'une même semaine ne sont pas indépendants).
# Le log stabilise la variance et rend les effets multiplicatifs (rapports).
# Tests des effets fixes : ANOVA avec ddl de Kenward-Roger, comme dans l'article.
ajuste <- function(leg) {
  m <- lmer(log_vc ~ circuit * production + semaine + (1 | lieu) + (1 | lot),
            data = filter(vc, legume == leg))
  print(anova(m, ddf = "Kenward-Roger"))
  m
}
m_sal <- ajuste("Salade")
m_tom <- ajuste("Tomate")

# Moyennes estimées (retransformées en mg/100 g) et rapports entre groupes.
# ATTENTION : l'article annonce une correction de Holm, mais pairs() sur les
# 4 combinaisons utilise par défaut la correction de Tukey (c'est ce que font les
# tableaux S5, S9, S12). On garde Tukey pour reproduire les valeurs publiées.
emm_tab <- function(m, leg) {
  e <- emmeans(m, ~ production + circuit, type = "response", tran = "log")
  list(moy = as.data.frame(e) |> mutate(legume = leg),
       comp = bind_rows(
         as.data.frame(pairs(emmeans(m, ~ circuit, type = "response", tran = "log"))) |> mutate(niveau = "circuit"),
         as.data.frame(pairs(emmeans(m, ~ production, type = "response", tran = "log"))) |> mutate(niveau = "production"),
         as.data.frame(pairs(e)) |> mutate(niveau = "combinaisons (Tukey)")) |> mutate(legume = leg))
}
r_sal <- emm_tab(m_sal, "Salade"); r_tom <- emm_tab(m_tom, "Tomate")
moy <- bind_rows(r_sal$moy, r_tom$moy); comp <- bind_rows(r_sal$comp, r_tom$comp)
print(moy); print(tibble::as_tibble(comp) |> select(legume, niveau, contrast, ratio, p.value), n = 30)

# 5. Figure -------------------------------------------------------------------
# Moyennes estimées par le modèle (barres, IC 95 %) + valeurs mesurées (points).
pts <- vc |> mutate(production = factor(production, levels = c("Bio", "Conventionnel")))
# Libellés sur deux lignes pour l'axe x
etiq <- function(x) sub(" \\(", "\n(", x)
fig <- ggplot(moy, aes(x = circuit, y = response, fill = production)) +
  geom_col(position = position_dodge(0.8), width = 0.75, alpha = 0.9) +
  geom_errorbar(aes(ymin = lower.CL, ymax = upper.CL), position = position_dodge(0.8), width = 0.2) +
  geom_point(data = pts, aes(y = vitamine_c, group = production),
             position = position_jitterdodge(jitter.width = 0.15, dodge.width = 0.8, seed = 1),
             size = 1.3, alpha = 0.45, colour = "grey20", show.legend = FALSE) +
  facet_wrap(~ legume, scales = "free_y") +
  scale_x_discrete(labels = etiq) +
  scale_fill_manual(values = c("Bio" = "#2a7a4b", "Conventionnel" = "#c9b37e"), name = NULL) +
  labs(x = NULL, y = "Vitamine C totale (mg/100 g de produit frais)",
       title = "Plus de vitamine C dans les légumes de la coopérative",
       subtitle = "Moyennes estimées (IC 95 %) ; points = échantillons, septembre 2025") +
  theme_minimal(base_size = 15) +
  theme(legend.position = "top", legend.justification = "left", panel.grid.major.x = element_blank(),
        strip.text = element_text(face = "bold", size = 15), plot.title = element_text(face = "bold"))
ggsave("figure_principale.png", fig, width = 10, height = 6.25, dpi = 160, bg = "white")

# 6. Export -------------------------------------------------------------------
write_csv(moy |> mutate(across(where(is.numeric), \(x) round(x, 2))), "moyennes_estimees.csv")
write_csv(comp |> select(legume, niveau, contrast, ratio, SE, df, p.value) |>
            mutate(across(where(is.numeric), \(x) round(x, 3))), "comparaisons.csv")
