class AssignedHandymanModel {
  final String id;
  final String username;
  final String image;
  final bool isLead;
  // Non-null means this handyman has a conflicting booking at the same time.
  // Only populated on assignable_handymen entries; always null on assigned_handymen.
  final String? conflictingOrderId;
  // Populated on handyman-side assigned_handymen entries (handyman_status/status).
  final String? status;

  // technicians_for_assignment only (newer server): live availability.
  /// free | busy | offline | no_gps
  final String? workerStatus;
  final bool isOwner;
  final String? distanceKm;
  final int? etaMin;
  final int? etaMax;
  final bool isNearest;

  /// Booking list only: handyman is online (null = server did not say).
  final bool? isOnline;

  const AssignedHandymanModel({
    required this.id,
    required this.username,
    required this.image,
    required this.isLead,
    this.conflictingOrderId,
    this.status,
    this.workerStatus,
    this.isOwner = false,
    this.distanceKm,
    this.etaMin,
    this.etaMax,
    this.isNearest = false,
    this.isOnline,
  });

  bool get hasConflict => conflictingOrderId != null;

  /// The server only accepts online technicians (and the online working owner).
  bool get canBeAssigned => workerStatus != 'offline';

  bool get hasEta => etaMin != null && etaMax != null;

  // Aliases used by handyman-side UI.
  String get displayName => username;
  String get profileImage => image;

  factory AssignedHandymanModel.fromJson(Map<String, dynamic> json) {
    return AssignedHandymanModel(
      id: json['id']?.toString() ?? '',
      username: json['display_name']?.toString() ??
          json['username']?.toString() ?? '',
      image: json['image']?.toString() ??
          json['profile_image']?.toString() ?? '',
      isLead: json['is_lead'] == true ||
          json['is_lead']?.toString() == '1' ||
          json['is_lead'] == 1,
      conflictingOrderId: json['conflicting_order_id']?.toString(),
      status: json['handyman_status']?.toString() ??
          (json.containsKey('is_nearest') ? null : json['status']?.toString()),
      workerStatus: json.containsKey('is_nearest') ? json['status']?.toString() : null,
      isOwner: json['is_owner']?.toString() == '1' || json['is_owner'] == true,
      distanceKm: json['distance_km']?.toString(),
      etaMin: int.tryParse(json['eta_min']?.toString() ?? ''),
      etaMax: int.tryParse(json['eta_max']?.toString() ?? ''),
      isNearest: json['is_nearest']?.toString() == '1' || json['is_nearest'] == true,
      isOnline: json.containsKey('is_online')
          ? json['is_online']?.toString() == '1' || json['is_online'] == true
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'username': username,
    'image': image,
    'is_lead': isLead ? 1 : 0,
    'conflicting_order_id': conflictingOrderId,
    'status': status,
  };

  AssignedHandymanModel copyWith({
    String? id,
    String? username,
    String? image,
    bool? isLead,
    String? conflictingOrderId,
    String? status,
  }) {
    return AssignedHandymanModel(
      id: id ?? this.id,
      username: username ?? this.username,
      image: image ?? this.image,
      isLead: isLead ?? this.isLead,
      conflictingOrderId: conflictingOrderId ?? this.conflictingOrderId,
      status: status ?? this.status,
    );
  }
}
