import 'package:fpdart/fpdart.dart';

import '../error/failures.dart';

/// Déballe un `Either` dans un fournisseur asynchrone : l'échec est LANCÉ
/// (il devient l'état d'erreur de l'écran), le succès est renvoyé.
extension EitherUnwrap<T> on Either<Failure, T> {
  T unwrap() => match((failure) => throw failure, (value) => value);

  /// Message d'erreur, ou `null` en cas de succès.
  String? get errorMessage => match((failure) => failure.message, (_) => null);
}
