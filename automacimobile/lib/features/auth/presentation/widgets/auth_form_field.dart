import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Champ de formulaire réutilisable pour le tunnel de connexion.
///
/// Encapsule un [TextFormField] pré-stylé. Centraliser ce widget évite de
/// répéter la même configuration à chaque étape (numéro, code, nom).
class AuthFormField extends StatelessWidget {
  const AuthFormField({
    super.key,
    required this.controller,
    required this.label,
    this.hintText,
    this.helperText,
    this.icon,
    this.keyboardType,
    this.validator,
    this.textInputAction,
    this.inputFormatters,
    this.autofillHints,
    this.textCapitalization = TextCapitalization.none,
    this.autofocus = false,
    this.enabled = true,
    this.onChanged,
    this.onSubmitted,
    this.style,
    this.textAlign = TextAlign.start,
  });

  /// Contrôle le texte saisi (créé et libéré par l'écran parent).
  final TextEditingController controller;

  /// Libellé flottant du champ.
  final String label;

  /// Texte d'aide affiché quand le champ est vide.
  final String? hintText;

  /// Précision affichée sous le champ.
  final String? helperText;

  /// Icône optionnelle affichée à gauche.
  final IconData? icon;

  final TextInputType? keyboardType;

  /// Fonction de validation : renvoie un message d'erreur, ou `null` si OK.
  final String? Function(String?)? validator;

  /// Action du bouton clavier (ex : « suivant », « valider »).
  final TextInputAction? textInputAction;

  /// Filtres de saisie (ex : chiffres uniquement, longueur maximale).
  final List<TextInputFormatter>? inputFormatters;

  /// Indices pour le remplissage automatique (numéro, code reçu, nom).
  final Iterable<String>? autofillHints;

  final TextCapitalization textCapitalization;
  final bool autofocus;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextStyle? style;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      validator: validator,
      inputFormatters: inputFormatters,
      autofillHints: autofillHints,
      textCapitalization: textCapitalization,
      autofocus: autofocus,
      enabled: enabled,
      onChanged: onChanged,
      onFieldSubmitted: onSubmitted,
      style: style,
      textAlign: textAlign,
      decoration: InputDecoration(
        labelText: label,
        hintText: hintText,
        helperText: helperText,
        helperMaxLines: 2,
        prefixIcon: icon != null ? Icon(icon) : null,
      ),
    );
  }
}
