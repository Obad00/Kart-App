import '../../../shared/widgets/social_row.dart';

class ProfileCompletionModel {
  // Prénom/nom du compte : envoyés seulement depuis la section "Informations
  // de base" (null ailleurs = inchangés côté backend).
  String? firstname;
  String? lastname;
  String? jobTitle;
  String? company;
  String? city;
  String? bio;
  String? phone;

  /// Numéro WhatsApp, s'il diffère du numéro d'appel (vide : le même).
  String? whatsappPhone;
  String? email;

  String? linkedin;
  String? instagram;
  String? tiktok;
  String? github;
  String? facebook;
  String? website;

  String? theme;
  String? plan;
  dynamic branding;

  List<String> activatedFields;
  bool isPublic;

  /// Apparaître dans l'annuaire Explorer (opt-in, séparé de [isPublic] :
  /// une carte absente de l'annuaire reste accessible par lien, QR et NFC).
  /// Absent d'un serveur plus ancien : false.
  bool listedInDirectory;
  bool catalogEntryEnabled;
  List<ExperienceModel> experiences;
  List<EducationModel> educations;
  List<String> interests;

  ProfileCompletionModel({
    this.firstname,
    this.lastname,
    this.jobTitle,
    this.company,
    this.city,
    this.bio,
    this.phone,
    this.whatsappPhone,
    this.email,
    this.linkedin,
    this.instagram,
    this.tiktok,
    this.github,
    this.facebook,
    this.website,
    this.theme,
    this.plan,
    this.branding,
    List<String>? activatedFields,
    this.isPublic = true,
    this.listedInDirectory = false,
    this.catalogEntryEnabled = false,
    List<ExperienceModel>? experiences,
    List<EducationModel>? educations,
    List<String>? interests,
  })  : activatedFields = activatedFields ?? [],
        experiences = experiences ?? [],
        educations = educations ?? [],
        interests = interests ?? [];

  factory ProfileCompletionModel.fromJson(Map<String, dynamic> json) {
    return ProfileCompletionModel(
      jobTitle: json['job_title'],
      company: json['company'],
      city: json['city'],
      bio: json['bio'],
      phone: json['phone'],
      whatsappPhone: json['whatsapp_phone'],
      email: json['email'],
      linkedin: json['linkedin'],
      instagram: json['instagram'],
      tiktok: json['tiktok'],
      github: json['github'],
      facebook: json['facebook'],
      website: json['website'],
      theme: json['theme'],
      plan: json['plan'],
      branding: json['branding'],
      activatedFields: (json['activated_fields'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      isPublic: json['is_public'] as bool? ?? true,
      listedInDirectory: json['listed_in_directory'] == true,
      catalogEntryEnabled: json['catalog_entry_enabled'] == true,
      experiences: (json['experiences'] as List?)
              ?.map((e) => ExperienceModel.fromJson(e))
              .toList() ??
          [],
      educations: (json['educations'] as List?)
              ?.map((e) => EducationModel.fromJson(e))
              .toList() ??
          [],
      interests:
          (json['interests'] as List?)?.map((e) => e.toString()).toList() ?? [],
    );
  }

  /// Un pseudo part en lien complet. Une ancienne valeur invalide n'est pas
  /// envoyée : le serveur la garde, et ne refuse pas le reste du profil.
  Map<String, String?> _networks() => {
        for (final (network, value) in [
          (SocialNetwork.linkedin, linkedin),
          (SocialNetwork.instagram, instagram),
          (SocialNetwork.tiktok, tiktok),
          (SocialNetwork.github, github),
          (SocialNetwork.facebook, facebook),
          (SocialNetwork.website, website),
        ])
          if (value == null || value.trim().isEmpty)
            network.name: value?.trim()
          else if (network.link(value) case final link?)
            network.name: '$link',
      };

  Map<String, dynamic> toJson() {
    return {
      if (firstname != null) "firstname": firstname,
      if (lastname != null) "lastname": lastname,
      "job_title": jobTitle,
      "company": company,
      "city": city,
      "bio": bio,
      "phone": phone,
      "whatsapp_phone": whatsappPhone,
      // Absent : non modifié. Envoyé à null, il serait effacé de la carte.
      if (email != null) "email": email,
      ..._networks(),
      "activated_fields": activatedFields,
      "is_public": isPublic,
      "listed_in_directory": listedInDirectory,
      "catalog_entry_enabled": catalogEntryEnabled,
      "experiences": experiences.map((e) => e.toJson()).toList(),
      "educations": educations.map((e) => e.toJson()).toList(),
      "interests": interests,
    };
  }
}

class ExperienceModel {
  String title;
  String company;
  String startDate;
  String? endDate;
  String description;

  ExperienceModel({
    required this.title,
    required this.company,
    required this.startDate,
    this.endDate,
    required this.description,
  });

  factory ExperienceModel.fromJson(Map<String, dynamic> json) {
    return ExperienceModel(
      title: json['title'] ?? '',
      company: json['company'] ?? '',
      startDate: json['start_date'] ?? '',
      endDate: json['end_date'],
      description: json['description'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      "title": title,
      "company": company,
      "start_date": startDate,
      "end_date": endDate,
      "description": description,
    };
  }
}

class EducationModel {
  String school;
  String degree;
  String field;
  int startYear;
  int endYear;

  EducationModel({
    required this.school,
    required this.degree,
    required this.field,
    required this.startYear,
    required this.endYear,
  });

  factory EducationModel.fromJson(Map<String, dynamic> json) {
    return EducationModel(
      school: json['school'] ?? '',
      degree: json['degree'] ?? '',
      field: json['field'] ?? '',
      startYear: json['start_year'] ?? 0,
      endYear: json['end_year'] ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      "school": school,
      "degree": degree,
      "field": field,
      "start_year": startYear,
      "end_year": endYear,
    };
  }
}
