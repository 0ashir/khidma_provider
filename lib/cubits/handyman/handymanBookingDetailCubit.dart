import '../../app/generalImports.dart';
import '../../data/repository/handyman/handymanBookingsRepository.dart';

abstract class HandymanBookingDetailState {}

class HandymanBookingDetailInitial extends HandymanBookingDetailState {}

class HandymanBookingDetailInProgress extends HandymanBookingDetailState {}

class HandymanBookingDetailSuccess extends HandymanBookingDetailState {
  final HandymanBookingDetail detail;
  HandymanBookingDetailSuccess(this.detail);
}

class HandymanBookingDetailFailure extends HandymanBookingDetailState {
  final String errorMessage;
  HandymanBookingDetailFailure(this.errorMessage);
}

class HandymanBookingDetailCubit extends Cubit<HandymanBookingDetailState> {
  HandymanBookingDetailCubit() : super(HandymanBookingDetailInitial());

  final HandymanBookingsRepository _repository = HandymanBookingsRepository();

  int _request = 0;

  Future<void> fetchBookingDetail(String orderId) async {
    final int request = ++_request;
    final HandymanBookingDetailState current = state;
    // Already showing this booking: keep it on screen while refreshing.
    bool showing =
        current is HandymanBookingDetailSuccess && current.detail.id == orderId;
    if (!showing) {
      try {
        final cached = await _repository.fetchBookingDetails(
          orderId: orderId,
          cachedOnly: true,
        );
        if (request != _request || isClosed) return;
        emit(HandymanBookingDetailSuccess(cached));
        showing = true;
      } catch (_) {}
    }
    try {
      if (!showing) emit(HandymanBookingDetailInProgress());
      final detail = await _repository.fetchBookingDetails(orderId: orderId);
      if (request != _request || isClosed) return;
      emit(HandymanBookingDetailSuccess(detail));
    } catch (e) {
      if (request != _request || isClosed) return;
      if (!showing) emit(HandymanBookingDetailFailure(e.toString()));
    }
  }

  void reset() => emit(HandymanBookingDetailInitial());
}
