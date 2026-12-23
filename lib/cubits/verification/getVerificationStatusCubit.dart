import 'package:edemand_partner/app/generalImports.dart';

abstract class GetVerificationStatusState {}

class GetVerificationStatusInitial extends GetVerificationStatusState {}

class GetVerificationStatusInProgress extends GetVerificationStatusState {}

class GetVerificationStatusSuccess extends GetVerificationStatusState {
  GetVerificationStatusSuccess(this.status);
  final VerificationStatusModel status;
}

class GetVerificationStatusFail extends GetVerificationStatusState {
  GetVerificationStatusFail(this.error);
  final String error;
}

class GetVerificationStatusCubit extends Cubit<GetVerificationStatusState> {
  GetVerificationStatusCubit() : super(GetVerificationStatusInitial());

  final AuthRepository _authRepository = AuthRepository();

  /// Shows the saved status at once (no "Verify" flash), then refreshes it.
  /// If the refresh fails, the saved status stays.
  Future<void> fetch() async {
    final VerificationStatusModel? cached =
        state is GetVerificationStatusSuccess
        ? (state as GetVerificationStatusSuccess).status
        : _authRepository.cachedVerificationStatus();
    emit(
      cached != null
          ? GetVerificationStatusSuccess(cached)
          : GetVerificationStatusInProgress(),
    );
    try {
      final VerificationStatusModel result = await _authRepository
          .getVerificationStatus();
      if (!isClosed) emit(GetVerificationStatusSuccess(result));
    } catch (e) {
      if (!isClosed && cached == null) {
        emit(GetVerificationStatusFail(e.toString()));
      }
    }
  }
}
