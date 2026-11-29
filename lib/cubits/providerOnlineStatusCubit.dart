import '../app/generalImports.dart';

/// The provider's two booking switches (server: partner_details.instant_enabled
/// and scheduled_enabled). Each works on its own; both OFF = no new bookings.
/// The server also moves both with the team (nobody can work → both OFF, a
/// handyman or "Me (Owner)" coming online → both ON).
enum BookingSwitch { instant, scheduled }

class ProviderOnlineStatusState {
  const ProviderOnlineStatusState({
    this.instant,
    this.scheduled,
    this.isLoading = false,
    this.updating,
    this.message,
    this.isError = false,
    this.messageId = 0,
  });

  /// Null until the first load finishes.
  final bool? instant;
  final bool? scheduled;
  final bool isLoading;

  /// The switch whose change is being saved, if any.
  final BookingSwitch? updating;

  /// Message to show once (server text); [messageId] changes with each one.
  final String? message;
  final bool isError;
  final int messageId;

  bool get isUpdating => updating != null;

  /// Older code paths: "online" = can receive any new booking.
  bool? get isOnline =>
      instant == null ? null : (instant! || (scheduled ?? false));

  bool? valueOf(BookingSwitch s) =>
      s == BookingSwitch.instant ? instant : scheduled;

  ProviderOnlineStatusState copyWith({
    bool? instant,
    bool? scheduled,
    bool? isLoading,
    BookingSwitch? updating,
    bool clearUpdating = false,
    String? message,
    bool? isError,
    int? messageId,
  }) {
    return ProviderOnlineStatusState(
      instant: instant ?? this.instant,
      scheduled: scheduled ?? this.scheduled,
      isLoading: isLoading ?? this.isLoading,
      updating: clearUpdating ? null : (updating ?? this.updating),
      message: message ?? this.message,
      isError: isError ?? this.isError,
      messageId: messageId ?? this.messageId,
    );
  }
}

class ProviderOnlineStatusCubit extends Cubit<ProviderOnlineStatusState> {
  ProviderOnlineStatusCubit() : super(const ProviderOnlineStatusState());

  static bool _flag(dynamic data, String key, {bool fallback = true}) {
    if (data is! Map || data[key] == null) return fallback;
    return (int.tryParse(data[key].toString()) ?? (fallback ? 1 : 0)) == 1;
  }

  Future<void> fetch() async {
    emit(state.copyWith(isLoading: true));
    try {
      final Map<String, dynamic> response = await ApiClient.post(
        url: ApiUrl.getProviderOnlineStatus,
        parameter: {},
        useAuthToken: true,
      );
      if (response['error'] == true) {
        throw ApiException(response['message'].toString());
      }
      final data = response['data'];
      // Older server: only is_online, used for both switches.
      final bool online = _flag(data, 'is_online');
      if (isClosed || state.isUpdating) return;
      emit(
        state.copyWith(
          instant: _flag(data, 'instant_enabled', fallback: online),
          scheduled: _flag(data, 'scheduled_enabled', fallback: online),
          isLoading: false,
        ),
      );
    } catch (_) {
      if (isClosed) return;
      // Keep the switches usable even if the status could not be loaded.
      emit(
        state.copyWith(
          instant: state.instant ?? true,
          scheduled: state.scheduled ?? true,
          isLoading: false,
        ),
      );
    }
  }

  Future<void> setSwitch(BookingSwitch which, bool on) async {
    if (state.isUpdating) return;
    final ProviderOnlineStatusState previous = state;
    emit(
      which == BookingSwitch.instant
          ? state.copyWith(instant: on, updating: which)
          : state.copyWith(scheduled: on, updating: which),
    );
    try {
      final Map<String, dynamic> response = await ApiClient.post(
        url: ApiUrl.setBookingSwitch,
        parameter: {
          'type': which == BookingSwitch.instant ? 'instant' : 'scheduled',
          'enabled': on ? 1 : 0,
        },
        useAuthToken: true,
      );
      if (response['error'] == true) {
        throw ApiException(response['message'].toString());
      }
      if (isClosed) return;
      final data = response['data'];
      emit(
        state.copyWith(
          instant: _flag(data, 'instant_enabled', fallback: state.instant ?? on),
          scheduled:
              _flag(data, 'scheduled_enabled', fallback: state.scheduled ?? on),
          clearUpdating: true,
          message: response['message']?.toString() ?? '',
          isError: false,
          messageId: state.messageId + 1,
        ),
      );
    } catch (e) {
      if (isClosed) return;
      emit(
        ProviderOnlineStatusState(
          instant: previous.instant,
          scheduled: previous.scheduled,
          message: e.toString(),
          isError: true,
          messageId: state.messageId + 1,
        ),
      );
    }
  }

  /// Older callers: one switch for both kinds of booking.
  Future<void> setOnline(bool online) async {
    await setSwitch(BookingSwitch.instant, online);
    await setSwitch(BookingSwitch.scheduled, online);
  }
}
