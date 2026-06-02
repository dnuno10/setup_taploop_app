String? _nullableString(dynamic value) {
  if (value == null) return null;
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}

int _intValue(dynamic value, {int fallback = 0}) {
  if (value is int) return value;
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

class SetupOrder {
  SetupOrder({
    required this.id,
    required this.orderNumber,
    required this.status,
    required this.quantity,
    required this.setupToken,
    required this.cards,
    this.stripeSessionId,
    this.stripeCustomerId,
    this.stripeSubscriptionId,
    this.customerName,
    this.customerEmail,
    this.customerPhone,
    this.planType,
    this.companyName,
    this.companyLogoUrl,
    this.brandPrimaryColor,
  });

  final String id;
  final String orderNumber;
  final String status;
  final int quantity;
  final String setupToken;
  final String? stripeSessionId;
  final String? stripeCustomerId;
  final String? stripeSubscriptionId;
  final String? customerName;
  final String? customerEmail;
  final String? customerPhone;
  final String? planType;
  final String? companyName;
  final String? companyLogoUrl;
  final String? brandPrimaryColor;
  final List<SetupCard> cards;

  factory SetupOrder.fromRpc(Map<String, dynamic> json) {
    final cardsJson = (json['cards'] as List? ?? const []);
    return SetupOrder(
      id: json['id'].toString(),
      orderNumber: json['order_number']?.toString() ?? '',
      status: json['status']?.toString() ?? 'pending_setup',
      quantity: _intValue(json['quantity'], fallback: cardsJson.length),
      setupToken: json['setup_token']?.toString() ?? '',
      stripeSessionId: _nullableString(json['stripe_session_id']),
      stripeCustomerId: _nullableString(json['stripe_customer_id']),
      stripeSubscriptionId: _nullableString(json['stripe_subscription_id']),
      customerName: _nullableString(json['customer_name']),
      customerEmail: _nullableString(json['customer_email']),
      customerPhone: _nullableString(json['customer_phone']),
      planType: _nullableString(json['plan_type']),
      companyName: _nullableString(json['company_name']),
      companyLogoUrl: _nullableString(json['company_logo_url']),
      brandPrimaryColor: _nullableString(json['brand_primary_color']),
      cards: cardsJson
          .map((e) => SetupCard.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }

  int get completedProfiles => cards.where((c) => c.profile.hasName).length;
  int get pvcCount => cards.where((c) => c.isPvc).length;
  int get metalCount => cards.where((c) => c.isMetal).length;
  bool get hasMixedCards => pvcCount > 0 && metalCount > 0;
  bool get isSubmitted => ['submitted', 'in_production', 'completed'].contains(status);
}

class SetupCard {
  SetupCard({
    required this.id,
    required this.cardNumber,
    required this.cardType,
    required this.status,
    required this.profile,
    this.productTitle,
    this.applicationId,
  });

  final String id;
  final String cardNumber;
  final String cardType;
  final String status;
  final SetupProfile profile;
  final String? productTitle;
  final String? applicationId;

  factory SetupCard.fromJson(Map<String, dynamic> json) {
    return SetupCard(
      id: json['id'].toString(),
      cardNumber: json['card_number']?.toString() ?? '',
      cardType: json['card_type']?.toString() ?? 'pvc',
      status: json['status']?.toString() ?? 'pending_data',
      productTitle: _nullableString(json['product_title']) ?? _nullableString(json['title']),
      applicationId: _nullableString(json['application_id']),
      profile: SetupProfile.fromJson(Map<String, dynamic>.from(json['profile'] as Map? ?? const {})),
    );
  }

  bool get isMetal => cardType.toLowerCase().contains('metal');
  bool get isPvc => !isMetal;

  String get typeLabel => isMetal ? 'Metálica NFC' : 'PVC NFC';
  String get typeDescription => isMetal
      ? 'Tarjeta premium metálica. Revisa bien qué datos van en esta tarjeta.'
      : 'Tarjeta PVC personalizada. Revisa bien qué datos van en esta tarjeta.';

  String label(int index) {
    final number = cardNumber.trim().isEmpty ? '#${index + 1}' : cardNumber.trim();
    return 'Tarjeta $number · $typeLabel';
  }
}

class SetupProfile {
  SetupProfile({
    required this.id,
    this.profileName,
    this.firstName,
    this.lastName,
    this.position,
    this.company,
    this.email,
    this.phone,
    this.website,
    this.linkedinUrl,
    this.instagramUrl,
    this.facebookUrl,
    this.twitterUrl,
    this.address,
    this.profilePhotoUrl,
    this.logoUrl,
    this.primaryColor,
    this.notes,
    required this.status,
  });

  final String id;
  final String? profileName;
  final String? firstName;
  final String? lastName;
  final String? position;
  final String? company;
  final String? email;
  final String? phone;
  final String? website;
  final String? linkedinUrl;
  final String? instagramUrl;
  final String? facebookUrl;
  final String? twitterUrl;
  final String? address;
  final String? profilePhotoUrl;
  final String? logoUrl;
  final String? primaryColor;
  final String? notes;
  final String status;

  factory SetupProfile.fromJson(Map<String, dynamic> json) {
    return SetupProfile(
      id: json['id']?.toString() ?? '',
      profileName: _nullableString(json['profile_name']),
      firstName: _nullableString(json['first_name']),
      lastName: _nullableString(json['last_name']),
      position: _nullableString(json['position']),
      company: _nullableString(json['company']),
      email: _nullableString(json['email']),
      phone: _nullableString(json['phone']),
      website: _nullableString(json['website']),
      linkedinUrl: _nullableString(json['linkedin_url']),
      instagramUrl: _nullableString(json['instagram_url']),
      facebookUrl: _nullableString(json['facebook_url']),
      twitterUrl: _nullableString(json['twitter_url']),
      address: _nullableString(json['address']),
      profilePhotoUrl: _nullableString(json['profile_photo_url']),
      logoUrl: _nullableString(json['logo_url']),
      primaryColor: _nullableString(json['primary_color']),
      notes: _nullableString(json['notes']),
      status: json['status']?.toString() ?? 'empty',
    );
  }

  bool get hasName => (firstName ?? '').trim().isNotEmpty;
}

class ProfileDraft {
  ProfileDraft({
    required this.profileId,
    this.sourceCardId,
    this.profileName = '',
    this.firstName = '',
    this.lastName = '',
    this.position = '',
    this.company = '',
    this.email = '',
    this.phone = '',
    this.website = '',
    this.linkedinUrl = '',
    this.instagramUrl = '',
    this.facebookUrl = '',
    this.twitterUrl = '',
    this.address = '',
    this.notes = '',
    this.profilePhotoUrl,
  });

  String profileId;
  String? sourceCardId;
  String profileName;
  String firstName;
  String lastName;
  String position;
  String company;
  String email;
  String phone;
  String website;
  String linkedinUrl;
  String instagramUrl;
  String facebookUrl;
  String twitterUrl;
  String address;
  String notes;
  String? profilePhotoUrl;

  factory ProfileDraft.fromProfile(SetupProfile p, {String? sourceCardId}) {
    return ProfileDraft(
      profileId: p.id,
      sourceCardId: sourceCardId,
      profileName: p.profileName ?? '',
      firstName: p.firstName ?? '',
      lastName: p.lastName ?? '',
      position: p.position ?? '',
      company: p.company ?? '',
      email: p.email ?? '',
      phone: p.phone ?? '',
      website: p.website ?? '',
      linkedinUrl: p.linkedinUrl ?? '',
      instagramUrl: p.instagramUrl ?? '',
      facebookUrl: p.facebookUrl ?? '',
      twitterUrl: p.twitterUrl ?? '',
      address: p.address ?? '',
      notes: p.notes ?? '',
      profilePhotoUrl: p.profilePhotoUrl,
    );
  }

  bool get hasRequiredName => firstName.trim().isNotEmpty;

  String get displayName {
    final fullName = '${firstName.trim()} ${lastName.trim()}'.trim();
    if (fullName.isNotEmpty) return fullName;
    if (profileName.trim().isNotEmpty) return profileName.trim();
    return '';
  }

  ProfileDraft copyForProfile(String newProfileId, {String? newSourceCardId}) {
    return ProfileDraft(
      profileId: newProfileId,
      sourceCardId: newSourceCardId ?? sourceCardId,
      profileName: profileName,
      firstName: firstName,
      lastName: lastName,
      position: position,
      company: company,
      email: email,
      phone: phone,
      website: website,
      linkedinUrl: linkedinUrl,
      instagramUrl: instagramUrl,
      facebookUrl: facebookUrl,
      twitterUrl: twitterUrl,
      address: address,
      notes: notes,
      profilePhotoUrl: profilePhotoUrl,
    );
  }

  void copyValuesFrom(ProfileDraft other) {
    profileName = other.profileName;
    firstName = other.firstName;
    lastName = other.lastName;
    position = other.position;
    company = other.company;
    email = other.email;
    phone = other.phone;
    website = other.website;
    linkedinUrl = other.linkedinUrl;
    instagramUrl = other.instagramUrl;
    facebookUrl = other.facebookUrl;
    twitterUrl = other.twitterUrl;
    address = other.address;
    notes = other.notes;
    profilePhotoUrl = other.profilePhotoUrl;
  }

  Map<String, dynamic> toPayload({String? logoUrl, String? primaryColor}) {
    final inferredProfileName = profileName.trim().isEmpty ? displayName : profileName.trim();
    return {
      'profile_name': inferredProfileName,
      'first_name': firstName.trim(),
      'last_name': lastName.trim(),
      'position': position.trim(),
      'company': company.trim(),
      'email': email.trim(),
      'phone': phone.trim(),
      'website': website.trim(),
      'linkedin_url': linkedinUrl.trim(),
      'instagram_url': instagramUrl.trim(),
      'facebook_url': facebookUrl.trim(),
      'twitter_url': twitterUrl.trim(),
      'address': address.trim(),
      'notes': notes.trim(),
      'profile_photo_url': profilePhotoUrl,
      'logo_url': logoUrl,
      'primary_color': primaryColor,
      'status': hasRequiredName ? 'completed' : 'draft',
    };
  }
}
