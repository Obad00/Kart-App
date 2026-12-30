enum ConnectionStatus { none, pendingSent, pendingReceived, contact }

/// Statut tel que l'API l'écrit, le même dans toutes ses réponses.
ConnectionStatus connectionStatusFromApi(dynamic value) => switch (value) {
      'pending_sent' => ConnectionStatus.pendingSent,
      'pending_received' => ConnectionStatus.pendingReceived,
      'contact' => ConnectionStatus.contact,
      _ => ConnectionStatus.none,
    };

class ExploreUser {
  final int id;
  final String name;
  final String? jobTitle;
  final String? company;
  final String? city;
  final String? avatar;
  final String? cardSlug;
  // Renseignés UNIQUEMENT par EventController::attendees(), et seulement
  // pour un collaborateur/admin de l'entreprise organisatrice — jamais
  // pour un participant lambda (le backend ne les envoie pas dans ce cas,
  // cf. commentaire côté API). Toujours null via ExploreController::index().
  final String? email;
  final String? phone;
  final ConnectionStatus connectionStatus;
  // Présent seulement quand connectionStatus != none — permet d'accepter/
  // refuser directement dans l'app (pas seulement depuis le mail).
  final int? connectionRequestId;
  // Présence jour J + id EventParticipant associé — renseignés UNIQUEMENT
  // par EventController::attendees() pour un collaborateur/admin de
  // l'entreprise organisatrice (jamais pour un participant lambda, ni via
  // ExploreController::index()) — cf. commentaire email/phone ci-dessus,
  // même logique de confidentialité côté backend.
  final bool? isPresent;
  final int? eventParticipantId;
  // 0-100, même calcul que le Kart Score du profil (cf. CompletionHelper)
  // — le backend trie déjà l'annuaire par score décroissant.
  final int completionScore;
  // Badge "Certifié" — calculé côté backend (ExploreController::
  // isCertifiedProfile()) : document professionnel vérifié OU sections du
  // profil toutes couvertes + score >= 85. Remonté côté produit : un
  // ancien seuil local (completionScore >= 90) pouvait diverger de la
  // vraie règle de certification, laissant des profils listés dans
  // "Profils certifiés" sans le badge ✓ à côté de leur nom — une seule
  // source de vérité désormais.
  final bool isCertified;
  // Inscrit il y a 14 jours ou moins (cf. ExploreController::index) —
  // badge "Nouveau" sur "Nouveaux profils sur KART".
  final bool isNew;

  ExploreUser({
    required this.id,
    required this.name,
    this.jobTitle,
    this.company,
    this.city,
    this.avatar,
    this.cardSlug,
    this.email,
    this.phone,
    this.connectionStatus = ConnectionStatus.none,
    this.connectionRequestId,
    this.isPresent,
    this.eventParticipantId,
    this.completionScore = 0,
    this.isCertified = false,
    this.isNew = false,
  });

  bool get hasCompleteProfile => isCertified;

  factory ExploreUser.fromJson(Map<String, dynamic> json) {
    return ExploreUser(
      id: int.tryParse(json['id'].toString()) ?? 0,
      name: json['name'] ?? '',
      jobTitle: json['jobTitle'],
      company: json['company'],
      city: json['city'],
      avatar: json['avatar'],
      cardSlug: json['cardSlug'],
      email: json['email'] as String?,
      phone: json['phone'] as String?,
      connectionStatus: connectionStatusFromApi(json['connectionStatus']),
      connectionRequestId: json['connectionRequestId'] != null
          ? int.tryParse(json['connectionRequestId'].toString())
          : null,
      isPresent: json['isPresent'] as bool?,
      eventParticipantId: json['eventParticipantId'] != null
          ? int.tryParse(json['eventParticipantId'].toString())
          : null,
      completionScore:
          int.tryParse(json['completionScore']?.toString() ?? '') ?? 0,
      isCertified: json['isCertified'] == true,
      isNew: json['isNew'] == true,
    );
  }

  ExploreUser copyWith({
    ConnectionStatus? connectionStatus,
    int? connectionRequestId,
    bool? isPresent,
  }) {
    return ExploreUser(
      id: id,
      name: name,
      jobTitle: jobTitle,
      company: company,
      city: city,
      avatar: avatar,
      cardSlug: cardSlug,
      email: email,
      phone: phone,
      connectionStatus: connectionStatus ?? this.connectionStatus,
      connectionRequestId: connectionRequestId ?? this.connectionRequestId,
      isPresent: isPresent ?? this.isPresent,
      eventParticipantId: eventParticipantId,
      completionScore: completionScore,
      isCertified: isCertified,
      isNew: isNew,
    );
  }
}
