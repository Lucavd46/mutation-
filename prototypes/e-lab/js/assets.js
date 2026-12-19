/* ==========================================================================
   js/assets.js — MANIFESTE DES VISUELS (propriété : agent VISUELS)
   Liste des ids de pièces dont le fichier assets/garments/<id>.svg EXISTE.
   M.renderOutfit / M.pieceImg n'affichent l'image que pour ces ids (sinon placeholder propre, zéro 404).
   Quand toutes les pièces sont livrées : M.assets = 'all';
   ========================================================================== */
window.M = window.M || {};
M.assets = 'all';
