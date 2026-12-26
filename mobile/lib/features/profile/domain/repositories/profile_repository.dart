import '../entities/deletion_request.dart';

abstract interface class ProfileRepository {
  Future<DeletionRequestResult> getDeletionStatus();

  /// Menjadwalkan penghapusan akun. [recoveryCode] membuktikan kepemilikan
  /// akun dan langsung terpakai.
  Future<DeletionRequestResult> submitDeletionRequest({
    required String recoveryCode,
  });

  Future<void> cancelDeletionRequest();

  Future<void> logout();
}
