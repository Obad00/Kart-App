import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/network/api_error.dart';
import '../../../core/ui/feedback/feedback_overlay.dart';
import '../providers/profile_completion_provider.dart';
import '../../digital_card/confirm_card_deactivation.dart';
import '../../digital_card/providers/card_provider.dart';
import '../../auth/providers/auth_provider.dart';
import '../../../core/theme/kart_tokens.dart';
import '../../../shared/widgets/glass_dialog.dart';
import '../../../shared/widgets/auth_text_field.dart';
import '../../../shared/widgets/auth_primary_button.dart';
import '../model/profile_completion_model.dart';
import '../../../shared/widgets/social_row.dart';
import '../../../shared/widgets/glass_sheet.dart';
import '../../profile/widgets/login_email.dart';
import '../../../core/theme/kart_type.dart';
import '../../../core/theme/kart_buttons.dart';

final List<String> _schools = [
  'Université Cheikh Anta Diop (UCAD)',
  'Université Gaston Berger (UGB)',
  'ESMT Dakar',
  'Sup De Co Dakar',
  'ESP Dakar',
  'IAM Dakar',
  'ISAE',
  'HECM',
  'ISI',
  'SUPINFO',
  'ESIG',
  'Harvard University',
  'MIT',
  'Stanford University',
];

final List<String> _degrees = [
  'Baccalauréat',
  'DUT',
  'BTS',
  'Licence',
  'Licence Professionnelle',
  'Master',
  'Master Spécialisé',
  'Ingénieur',
  'Doctorat (PhD)',
  'MBA',
];

final List<String> _fields = [
  'Informatique',
  'Développement Mobile',
  'Développement Web',
  'Intelligence Artificielle',
  'Data Science',
  'Cybersécurité',
  'Réseaux & Télécoms',
  'Finance',
  'Marketing Digital',
  'Design UI/UX',
  'Gestion de projet',
  'Entrepreneuriat',
  'Ressources Humaines',
];

/// [section] restreint le formulaire à une seule partie : 'basic', 'social',
/// 'experiences' ou 'educations'. `null` (par défaut) affiche tout.
///
/// [addOnly] — seulement pour 'experiences'/'educations' : n'affiche pas
/// les entrées déjà existantes, juste une carte vierge à remplir (la
/// sauvegarde les ajoute aux entrées existantes sans y toucher). Utilisé
/// par le bouton "+" de la page Profil, qui doit permettre d'ajouter une
/// expérience/formation sans se retrouver face à la liste complète —
/// réservée à "Voir tout"/"Modifier" (gestion complète, avec suppression).
///
/// [editIndex] — seulement pour 'experiences'/'educations' : n'affiche que
/// l'entrée à cet index (dans la liste triée passée par l'appelant), pour
/// modifier/supprimer UNE entrée précise sans faire apparaître toutes les
/// autres. Utilisé quand on tape directement une expérience/formation dans
/// l'aperçu ou "Voir tout" — jusqu'ici ça ouvrait par erreur la liste
/// complète, indissociable d'une simple consultation.
class CompletionFormPage extends StatefulWidget {
  final String? section;
  final bool addOnly;
  final int? editIndex;

  const CompletionFormPage({
    super.key,
    this.section,
    this.addOnly = false,
    this.editIndex,
  });

  @override
  State<CompletionFormPage> createState() => _CompletionFormPageState();
}

class _CompletionFormPageState extends State<CompletionFormPage> {
  final _formKey = GlobalKey<FormState>();

  final _firstnameCtrl = TextEditingController();
  final _lastnameCtrl = TextEditingController();
  final _jobCtrl = TextEditingController();
  final _companyCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _bioCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _whatsappCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _linkedinCtrl = TextEditingController();
  final _instagramCtrl = TextEditingController();
  final _tiktokCtrl = TextEditingController();
  final _githubCtrl = TextEditingController();
  final _facebookCtrl = TextEditingController();
  final _websiteCtrl = TextEditingController();

  final Map<String, bool> _activeFields = {
    'phone': false,
    'email': false,
    'linkedin': false,
    'instagram': false,
    'tiktok': false,
    'github': false,
    'facebook': false,
    'website': false,
  };

  bool _isPublic = true;
  bool _listedInDirectory = false;
  bool _catalogEntryEnabled = false;

  final List<Map<String, TextEditingController>> _experiences = [];
  final List<Map<String, TextEditingController>> _educations = [];

  bool loading = false;
  String? _errorMessage;

  late final _networkCtrls = {
    SocialNetwork.linkedin: _linkedinCtrl,
    SocialNetwork.instagram: _instagramCtrl,
    SocialNetwork.tiktok: _tiktokCtrl,
    SocialNetwork.github: _githubCtrl,
    SocialNetwork.facebook: _facebookCtrl,
    SocialNetwork.website: _websiteCtrl,
  };
  final _networkKeys = {for (final network in SocialNetwork.values) network: GlobalKey()};

  /// Valeurs déjà enregistrées, pour reconnaître une ancienne valeur invalide.
  Map<SocialNetwork, String> _storedNetworks = {};

  /// Enregistrement déjà tenté : les erreurs suivent alors la saisie.
  bool _networksChecked = false;

  bool _unchanged(SocialNetwork network) => _networkCtrls[network]!.text == _storedNetworks[network];

  String? _networkError(SocialNetwork network) {
    final problem = network.inputProblem(_networkCtrls[network]!.text);
    if (problem == null) return null;
    if (_unchanged(network)) return '$problem Il reste enregistré tel quel : corrigez-le ou effacez-le.';
    return _networksChecked ? problem : null;
  }

  /// Vrai si une saisie nouvelle empêche d'enregistrer. Une ancienne valeur
  /// laissée telle quelle ne bloque rien.
  bool _stopOnNetworkError() {
    final wrong = _networkCtrls.keys.where((n) => !_unchanged(n) && n.inputProblem(_networkCtrls[n]!.text) != null).firstOrNull;
    if (wrong == null) return false;
    setState(() => _networksChecked = true);
    final field = _networkKeys[wrong]!.currentContext;
    if (field != null) {
      Scrollable.ensureVisible(field, alignment: 0.2, duration: const Duration(milliseconds: 250));
    }
    FeedbackOverlay.showError(context, title: 'Profil non enregistré', subtitle: wrong.inputProblem(_networkCtrls[wrong]!.text)!);
    return true;
  }

  List<Widget> _networkField(SocialNetwork network, {required String label, required IconData icon, required String hint, required String switchTitle}) => [
        AuthTextField(
          key: _networkKeys[network],
          label: label,
          controller: _networkCtrls[network]!,
          keyboardType: TextInputType.url,
          prefixIcon: icon,
          hint: hint,
          helperText: network.inputHelp,
          errorText: _networkError(network),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        _buildPremiumSwitch(
          title: switchTitle,
          value: _activeFields[network.name] ?? false,
          onChanged: (v) => setState(() => _activeFields[network.name] = v),
        ),
      ];

  bool _showSection(String key) =>
      widget.section == null || widget.section == key;

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      if (!mounted) return;
      final p = context.read<ProfileCompletionProvider>();
      await p.load();
      if (!mounted) return;

      final m = p.model;
      final user = context.read<AuthProvider>().user;
      _firstnameCtrl.text = user?.firstname ?? '';
      _lastnameCtrl.text = user?.lastname ?? '';
      _jobCtrl.text = m.jobTitle ?? '';
      _companyCtrl.text = m.company ?? '';
      _cityCtrl.text = m.city ?? '';
      _bioCtrl.text = m.bio ?? '';
      _phoneCtrl.text = m.phone ?? '';
      _whatsappCtrl.text = m.whatsappPhone ?? '';
      _emailCtrl.text = m.email ?? '';
      _linkedinCtrl.text = m.linkedin ?? '';
      _instagramCtrl.text = m.instagram ?? '';
      _tiktokCtrl.text = m.tiktok ?? '';
      _githubCtrl.text = m.github ?? '';
      _facebookCtrl.text = m.facebook ?? '';
      _websiteCtrl.text = m.website ?? '';
      _storedNetworks = _networkCtrls.map((network, ctrl) => MapEntry(network, ctrl.text));

      for (final field in m.activatedFields) {
        if (_activeFields.containsKey(field)) {
          _activeFields[field] = true;
        }
      }
      _isPublic = m.isPublic;
      _listedInDirectory = m.listedInDirectory;
      _catalogEntryEnabled = m.catalogEntryEnabled;

      // addOnly : on ne recharge PAS les entrées déjà existantes de la
      // section concernée — seulement une carte vierge, pour que "+"
      // n'affiche jamais "les autres" (cf. doc de [CompletionFormPage]).
      // Elles restent bien sûr préservées à la sauvegarde (cf. _save).
      // editIndex : une seule entrée précise (modifier/supprimer celle-ci
      // sans faire apparaître les autres) — priorité sur addOnly, les deux
      // ne sont jamais utilisés ensemble par les appelants.
      if (widget.editIndex != null && widget.section == 'experiences') {
        final exp = m.experiences[widget.editIndex!];
        _experiences.add({
          'title': TextEditingController(text: exp.title),
          'company': TextEditingController(text: exp.company),
          'start_date': TextEditingController(text: exp.startDate),
          'end_date': TextEditingController(text: exp.endDate ?? ''),
          'description': TextEditingController(text: exp.description),
        });
      } else if (widget.addOnly && widget.section == 'experiences') {
        _experiences.add(_blankExperienceControllers());
      } else {
        for (final exp in m.experiences) {
          _experiences.add({
            'title': TextEditingController(text: exp.title),
            'company': TextEditingController(text: exp.company),
            'start_date': TextEditingController(text: exp.startDate),
            'end_date': TextEditingController(text: exp.endDate ?? ''),
            'description': TextEditingController(text: exp.description),
          });
        }
      }

      if (widget.editIndex != null && widget.section == 'educations') {
        final edu = m.educations[widget.editIndex!];
        _educations.add({
          'school': TextEditingController(text: edu.school),
          'degree': TextEditingController(text: edu.degree),
          'field': TextEditingController(text: edu.field),
          'start_year': TextEditingController(text: edu.startYear.toString()),
          'end_year': TextEditingController(text: edu.endYear.toString()),
        });
      } else if (widget.addOnly && widget.section == 'educations') {
        _educations.add(_blankEducationControllers());
      } else {
        for (final edu in m.educations) {
          _educations.add({
            'school': TextEditingController(text: edu.school),
            'degree': TextEditingController(text: edu.degree),
            'field': TextEditingController(text: edu.field),
            'start_year': TextEditingController(text: edu.startYear.toString()),
            'end_year': TextEditingController(text: edu.endYear.toString()),
          });
        }
      }

      setState(() {});
    });
  }

  @override
  void dispose() {
    _jobCtrl.dispose();
    _companyCtrl.dispose();
    _cityCtrl.dispose();
    _bioCtrl.dispose();
    _phoneCtrl.dispose();
    _whatsappCtrl.dispose();
    _emailCtrl.dispose();
    _firstnameCtrl.dispose();
    _lastnameCtrl.dispose();
    _linkedinCtrl.dispose();
    _instagramCtrl.dispose();
    _tiktokCtrl.dispose();
    _githubCtrl.dispose();
    _facebookCtrl.dispose();
    _websiteCtrl.dispose();
    for (final exp in _experiences) {
      for (final ctrl in exp.values) {
        ctrl.dispose();
      }
    }
    for (final edu in _educations) {
      for (final ctrl in edu.values) {
        ctrl.dispose();
      }
    }
    super.dispose();
  }

  Map<String, TextEditingController> _blankExperienceControllers() => {
        'title': TextEditingController(),
        'company': TextEditingController(),
        'start_date': TextEditingController(),
        'end_date': TextEditingController(),
        'description': TextEditingController(),
      };

  Map<String, TextEditingController> _blankEducationControllers() => {
        'school': TextEditingController(),
        'degree': TextEditingController(),
        'field': TextEditingController(),
        'start_year': TextEditingController(),
        'end_year': TextEditingController(),
      };

  void _addExperience() {
    setState(() {
      _experiences.add(_blankExperienceControllers());
    });
  }

  void _removeExperience(int index) {
    setState(() {
      for (final ctrl in _experiences[index].values) {
        ctrl.dispose();
      }
      _experiences.removeAt(index);
    });
  }

  void _addEducation() {
    setState(() {
      _educations.add(_blankEducationControllers());
    });
  }

  void _removeEducation(int index) {
    setState(() {
      for (final ctrl in _educations[index].values) {
        ctrl.dispose();
      }
      _educations.removeAt(index);
    });
  }

  Future<void> _pickDate(TextEditingController controller) async {
    DateTime initial = DateTime.now();
    if (controller.text.isNotEmpty) {
      final parsed = DateTime.tryParse(controller.text);
      if (parsed != null) initial = parsed;
    }
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1970),
      lastDate: DateTime(2050),
    );
    if (picked != null) {
      controller.text =
          '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
      setState(() {});
    }
  }

  Future<void> _pickYear(TextEditingController controller) async {
    final now = DateTime.now();
    int selectedYear = int.tryParse(controller.text) ?? now.year;

    await showDialog(
      context: context,
      // Même fenêtre verre que les autres popups de l'app.
      builder: (context) => GlassDialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Sélectionner une année',
              style: TextStyle(
                fontFamily: KartType.titles,
                fontSize: KartType.sectionTitle,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: 300,
              height: 300,
              child: YearPicker(
                firstDate: DateTime(1970),
                lastDate: DateTime(2050),
                selectedDate: DateTime(selectedYear),
                onChanged: (DateTime dateTime) {
                  controller.text = dateTime.year.toString();
                  setState(() {});
                  Navigator.pop(context);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _stopOnNetworkError()) return;

    final editsBasic = _showSection('basic');
    if (editsBasic &&
        (_firstnameCtrl.text.trim().isEmpty ||
            _lastnameCtrl.text.trim().isEmpty)) {
      setState(() => _errorMessage = 'Le prénom et le nom sont obligatoires.');
      return;
    }
    final newEmail = _emailCtrl.text.trim();

    setState(() {
      loading = true;
      _errorMessage = null;
    });

    final p = context.read<ProfileCompletionProvider>();

    final draftedExperiences = _experiences.map((exp) {
      return ExperienceModel(
        title: exp['title']!.text,
        company: exp['company']!.text,
        startDate: exp['start_date']!.text,
        endDate: exp['end_date']!.text.isEmpty ? null : exp['end_date']!.text,
        description: exp['description']!.text,
      );
    }).toList();

    final draftedEducations = _educations.map((edu) {
      return EducationModel(
        school: edu['school']!.text,
        degree: edu['degree']!.text,
        field: edu['field']!.text,
        startYear: int.tryParse(edu['start_year']!.text) ?? 0,
        endYear: int.tryParse(edu['end_year']!.text) ?? 0,
      );
    }).toList();

    // addOnly : _experiences/_educations ne contiennent que les nouvelles
    // entrées en cours de saisie (cf. initState) — on les ajoute à celles
    // déjà existantes (chargées mais jamais affichées ici) au lieu de les
    // remplacer, sinon la sauvegarde effacerait tout le reste.
    // editIndex : seule CETTE entrée a été chargée/éditée — on la remplace
    // à sa place dans la liste complète (ou on la retire si elle a été
    // supprimée, cf. _removeExperience/_removeEducation).
    final List<ExperienceModel> experiences;
    if (widget.editIndex != null && widget.section == 'experiences') {
      experiences = List.of(p.model.experiences);
      if (draftedExperiences.isEmpty) {
        experiences.removeAt(widget.editIndex!);
      } else {
        experiences[widget.editIndex!] = draftedExperiences.first;
      }
    } else if (widget.addOnly && widget.section == 'experiences') {
      experiences = [...p.model.experiences, ...draftedExperiences];
    } else {
      experiences = draftedExperiences;
    }

    final List<EducationModel> educations;
    if (widget.editIndex != null && widget.section == 'educations') {
      educations = List.of(p.model.educations);
      if (draftedEducations.isEmpty) {
        educations.removeAt(widget.editIndex!);
      } else {
        educations[widget.editIndex!] = draftedEducations.first;
      }
    } else if (widget.addOnly && widget.section == 'educations') {
      educations = [...p.model.educations, ...draftedEducations];
    } else {
      educations = draftedEducations;
    }

    final updated = ProfileCompletionModel(
      // Prénom, nom et email ne sont envoyés que depuis la section où on les
      // modifie. L'email est celui affiché sur la carte (propre à la carte,
      // pas l'email de connexion) : il ne doit jamais changer en enregistrant
      // une expérience ou une formation.
      firstname: editsBasic ? _firstnameCtrl.text.trim() : null,
      lastname: editsBasic ? _lastnameCtrl.text.trim() : null,
      jobTitle: _jobCtrl.text,
      company: _companyCtrl.text,
      city: _cityCtrl.text,
      bio: _bioCtrl.text,
      phone: _phoneCtrl.text,
      whatsappPhone: _whatsappCtrl.text.trim(),
      email: editsBasic ? newEmail : null,
      // Pseudos complétés à l'envoi (cf. ProfileCompletionModel.toJson).
      linkedin: _linkedinCtrl.text,
      instagram: _instagramCtrl.text,
      tiktok: _tiktokCtrl.text,
      github: _githubCtrl.text,
      facebook: _facebookCtrl.text,
      website: _websiteCtrl.text,
      experiences: experiences,
      educations: educations,
      // Ce formulaire n'édite jamais les centres d'intérêt (cf.
      // InterestsEditorSheet) — on reprend tel quel ce qui était chargé,
      // sinon chaque sauvegarde ici les effacerait silencieusement.
      interests: p.model.interests,
      activatedFields: _activeFields.entries
          .where((e) => e.value)
          .map((e) => e.key)
          .toList(),
      isPublic: _isPublic,
      // Une carte non publique n'est jamais dans l'annuaire.
      listedInDirectory: _isPublic && _listedInDirectory,
      catalogEntryEnabled: _catalogEntryEnabled,
    );

    try {
      final ok = await p.service.update(updated);

      if (!mounted) return;

      if (ok) {
        p.updateModel(updated);
        // La carte du profil (en-tête de ProfilePage, PublicCardPage...) lit
        // ses données depuis CardProvider, pas ProfileCompletionProvider —
        // même principe que InterestsEditorSheet._save(). Sans ça, une bio/
        // un poste/une entreprise modifiés ici ne se voyaient qu'après avoir
        // quitté l'onglet Profil et y être revenu (ce qui recharge tout).
        if (mounted) {
          await context.read<CardProvider>().loadCardSummary();
        }
        // Nom/email du compte affichés ailleurs (en-tête du profil...).
        if (mounted && editsBasic) {
          await context.read<AuthProvider>().loadMe();
        }
      }

      if (!mounted) return;
      setState(() {
        loading = false;
        _errorMessage = ok ? null : 'Une erreur est survenue';
      });

      // Même message que la déconnexion, en haut de l'écran, visible après
      // la fermeture de la fiche (il est posé sur l'Overlay du Navigator).
      if (ok) {
        FeedbackOverlay.showSuccess(
          context,
          title: 'Profil mis à jour',
          subtitle: 'Vos modifications sont enregistrées.',
        );
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loading = false;
        // Avant : toujours "Erreur serveur", même pour un 422 de validation
        // (ex: bio > 500 caractères) — l'utilisateur n'avait aucun moyen de
        // savoir quel champ posait problème. getErrorMessage extrait le
        // message précis renvoyé par Laravel quand il y en a un.
        _errorMessage = getErrorMessage(
          e,
          fallback: 'Erreur serveur. Veuillez réessayer.',
        );
      });
      debugPrint('Profile update error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return GlassSheet(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: DraggableScrollableSheet(
        initialChildSize: 0.92,
        minChildSize: 0.5,
        maxChildSize: 0.97,
        expand: false,
        builder: (_, scrollController) => Form(
          key: _formKey,
          child: ListView(
            controller: scrollController,
            // + viewInsets.bottom : sans cette marge qui grandit avec le
            // clavier, la liste n'a pas assez d'espace pour faire défiler un
            // champ (date, sélecteur...) au-dessus du clavier une fois
            // ouvert — il restait masqué, inaccessible sans le refermer.
            padding: EdgeInsets.fromLTRB(
                20, 0, 20, 40 + MediaQuery.of(context).viewInsets.bottom),
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: colors.onSurface.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF3B82F6).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.edit_outlined,
                        color: Color(0xFF3B82F6), size: 20),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Compléter mon profil',
                          style: TextStyle(
                              fontFamily: KartType.titles,
                              fontSize: KartType.sectionTitle, fontWeight: FontWeight.w600),
                        ),
                        Text(
                          'Renseignez vos informations',
                          style: TextStyle(
                              fontSize: KartType.secondary,
                              color: colors.onSurface.withValues(alpha: 0.65)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              if (_errorMessage != null)
                _buildAlert(_errorMessage!, Colors.red, Icons.error_outline),
              if (_showSection('basic')) ...[
                _buildSectionHeader(
                    colors, Icons.person_outline, 'Informations de base'),
                const SizedBox(height: 12),
                AuthTextField(
                    label: 'Prénom',
                    controller: _firstnameCtrl,
                    prefixIcon: Icons.badge_outlined,
                    hint: 'Ex: Adama'),
                const SizedBox(height: 12),
                AuthTextField(
                    label: 'Nom',
                    controller: _lastnameCtrl,
                    prefixIcon: Icons.badge_outlined,
                    hint: 'Ex: Dabo'),
                const SizedBox(height: 12),
                AuthTextField(
                    label: 'Poste',
                    controller: _jobCtrl,
                    prefixIcon: Icons.work_outline,
                    hint: 'Ex: Développeur Flutter'),
                const SizedBox(height: 12),
                AuthTextField(
                    label: 'Entreprise',
                    controller: _companyCtrl,
                    prefixIcon: Icons.business_outlined,
                    hint: 'Nom de votre entreprise'),
                const SizedBox(height: 12),
                AuthTextField(
                    label: 'Ville',
                    controller: _cityCtrl,
                    prefixIcon: Icons.location_on_outlined,
                    // Sert à "Professionnels près de vous" dans Explorer —
                    // rapprochement par ville, pas de géolocalisation GPS.
                    hint: 'Ex: Dakar'),
                const SizedBox(height: 12),
                AuthTextField(
                    label: 'Bio',
                    controller: _bioCtrl,
                    prefixIcon: Icons.notes_outlined,
                    maxLines: 4,
                    minLines: 3,
                    // Aligné sur bio => ['nullable','string','max:500'] côté
                    // backend (DigitalCardController::updateSummary) — sans
                    // ça, dépasser 500 caractères n'était découvert qu'au
                    // 422 renvoyé par l'enregistrement.
                    maxLength: 500,
                    hint:
                        'Quelques phrases pour vous présenter, affichées en tête de votre profil'),
                const SizedBox(height: 12),
                AuthTextField(
                    label: 'Téléphone',
                    controller: _phoneCtrl,
                    prefixIcon: Icons.phone_outlined,
                    keyboardType: TextInputType.phone,
                    hint: 'Ex: +221 77 123 45 67'),
                const SizedBox(height: 8),
                _buildPremiumSwitch(
                  title: 'Afficher le téléphone sur ma carte',
                  value: _activeFields['phone'] ?? false,
                  onChanged: (v) => setState(() => _activeFields['phone'] = v),
                ),
                const SizedBox(height: 12),
                // Second numéro : le bouton WhatsApp de la carte l'utilise ;
                // vide, il reprend le numéro d'appel ci-dessus.
                AuthTextField(
                    label: 'Numéro WhatsApp (si différent)',
                    controller: _whatsappCtrl,
                    prefixIcon: Icons.chat_outlined,
                    keyboardType: TextInputType.phone,
                    hint: 'Vide : le même que le téléphone'),
                const SizedBox(height: 12),
                AuthTextField(
                    // Email affiché sur la carte, propre à la carte. L'email
                    // de connexion est rappelé juste en dessous
                    // (LoginEmailNotice) et se change dans sa propre
                    // fenêtre, avec vérification.
                    label: 'Email affiché sur la carte',
                    controller: _emailCtrl,
                    prefixIcon: Icons.email_outlined,
                    keyboardType: TextInputType.emailAddress,
                    hint: 'votre@email.com'),
                const SizedBox(height: 6),
                LoginEmailNotice(
                  cardEmail: _emailCtrl,
                  onUseOnCard: (email) => setState(() => _emailCtrl.text = email),
                ),
                const SizedBox(height: 8),
                _buildPremiumSwitch(
                  title: 'Afficher l\'email sur ma carte',
                  value: _activeFields['email'] ?? false,
                  onChanged: (v) => setState(() => _activeFields['email'] = v),
                ),
                const SizedBox(height: 24),
                _buildSectionHeader(
                    colors, Icons.public, 'Visibilité de la carte'),
                const SizedBox(height: 12),
                _buildPremiumSwitch(
                  key: const Key('card-active'),
                  title: 'Carte active (lien, QR code et carte NFC)',
                  subtitle: 'Désactivée, votre carte ne s\'ouvre plus pour personne.',
                  value: _isPublic,
                  onChanged: _setPublic,
                ),
                const SizedBox(height: 12),
                // Annuaire : indépendant du lien, du QR et de la carte NFC,
                // qui continuent de fonctionner si la carte est active.
                _buildPremiumSwitch(
                  key: const Key('listed-in-directory'),
                  title: 'Visible dans l\'annuaire Explorer',
                  subtitle: _isPublic
                      ? 'Les membres KART peuvent vous trouver. Sinon, votre lien, votre QR code et votre carte NFC fonctionnent quand même.'
                      : 'Activez d\'abord votre carte.',
                  value: _isPublic && _listedInDirectory,
                  onChanged: _isPublic
                      ? (v) => setState(() => _listedInDirectory = v)
                      : null,
                ),
                const SizedBox(height: 12),
                _buildPremiumSwitch(
                  key: const Key('catalog-entry-enabled'),
                  title: 'Je vends des produits',
                  subtitle:
                      'Active le raccourci Catalogue dans « Ma carte ». La publication de vos produits reste un réglage séparé.',
                  value: _catalogEntryEnabled,
                  onChanged: (v) =>
                      setState(() => _catalogEntryEnabled = v),
                ),
                const SizedBox(height: 24),
              ],
              if (_showSection('social')) ...[
                _buildSectionHeader(
                    colors, Icons.share_outlined, 'Réseaux sociaux'),
                const SizedBox(height: 12),
                ..._networkField(SocialNetwork.linkedin, label: 'LinkedIn', icon: Icons.work_outline, hint: 'https://linkedin.com/in/...', switchTitle: 'Afficher LinkedIn sur ma carte'),
                const SizedBox(height: 12),
                ..._networkField(SocialNetwork.instagram, label: 'Instagram', icon: Icons.camera_alt_outlined, hint: 'https://instagram.com/...', switchTitle: 'Afficher Instagram sur ma carte'),
                const SizedBox(height: 12),
                ..._networkField(SocialNetwork.tiktok, label: 'TikTok', icon: Icons.music_note_outlined, hint: 'https://tiktok.com/@...', switchTitle: 'Afficher TikTok sur ma carte'),
                const SizedBox(height: 12),
                ..._networkField(SocialNetwork.github, label: 'GitHub', icon: Icons.code, hint: 'https://github.com/...', switchTitle: 'Afficher GitHub sur ma carte'),
                const SizedBox(height: 12),
                ..._networkField(SocialNetwork.facebook, label: 'Facebook', icon: Icons.facebook, hint: 'https://facebook.com/...', switchTitle: 'Afficher Facebook sur ma carte'),
                const SizedBox(height: 12),
                ..._networkField(SocialNetwork.website, label: 'Site web / Portfolio', icon: Icons.language, hint: 'https://votresite.com', switchTitle: 'Afficher le site web sur ma carte'),
                const SizedBox(height: 24),
              ],
              if (_showSection('experiences')) ...[
                _buildSectionHeader(
                  colors,
                  Icons.history,
                  'Expériences',
                  // editIndex : une seule entrée affichée, "+" n'a pas de
                  // sens ici (ajouter en passerait par le bouton dédié de
                  // la page Profil, pas ce mode d'édition ciblée).
                  trailing: widget.editIndex != null
                      ? null
                      : _buildAddButton(_addExperience),
                ),
                const SizedBox(height: 12),
                if (_experiences.isEmpty)
                  _buildEmptyState(colors, 'Aucune expérience',
                      'Ajoutez votre première expérience', Icons.work_outline),
                ..._experiences.asMap().entries.map((entry) {
                  return _buildExperienceCard(colors, entry.key, entry.value);
                }),
                const SizedBox(height: 24),
              ],
              if (_showSection('educations')) ...[
                _buildSectionHeader(
                  colors,
                  Icons.school_outlined,
                  'Formation',
                  trailing: widget.editIndex != null
                      ? null
                      : _buildAddButton(_addEducation),
                ),
                const SizedBox(height: 12),
                if (_educations.isEmpty)
                  _buildEmptyState(
                      colors,
                      'Aucune formation',
                      'Ajoutez votre première formation',
                      Icons.school_outlined),
                ..._educations.asMap().entries.map((entry) {
                  return _buildEducationCard(colors, entry.key, entry.value);
                }),
              ],
              const SizedBox(height: 32),
              AuthPrimaryButton(
                label: 'Sauvegarder',
                loading: loading,
                onTap: _save,
                icon: Icons.check_rounded,
              ),
              const SizedBox(height: 12),
              Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    'Annuler',
                    style: TextStyle(
                        color: colors.onSurface.withValues(alpha: 0.65)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildExperienceCard(
    ColorScheme colors,
    int index,
    Map<String, TextEditingController> exp,
  ) {
    // Plus de carte (fond + bordure) : cf. commentaire de
    // ProfilePage._buildSection. Un séparateur (au lieu du bloc suivant qui
    // se contentait de l'espacement) garde les entrées distinctes quand il
    // y en a plusieurs, puisque l'encart qui les délimitait a disparu.
    return Padding(
      padding: EdgeInsets.only(top: index > 0 ? 24 : 0, bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (index > 0) ...[
            Divider(color: colors.onSurface.withValues(alpha: 0.08)),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              // Pas de titre sur la première : la section porte déjà
              // "Expériences" juste au-dessus (titre en double sinon). Le
              // numéro ne sert qu'à distinguer les suivantes.
              if (index > 0) ...[
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF3B82F6).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.work_outline,
                      size: 16, color: Color(0xFF3B82F6)),
                ),
                const SizedBox(width: 10),
                Text(
                  'Expérience ${index + 1}',
                  style: const TextStyle(
                      fontSize: KartType.secondary,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF3B82F6)),
                ),
              ],
              const Spacer(),
              GestureDetector(
                onTap: () => _removeExperience(index),
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.red.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.delete_outline,
                      size: 16, color: Colors.red),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AuthTextField(
              label: 'Titre du poste',
              controller: exp['title']!,
              prefixIcon: Icons.badge_outlined,
              // Grandit avec le texte (jusqu'à 3 lignes) au lieu de le
              // masquer, avec une limite et un compteur comme la bio.
              minLines: 1,
              maxLines: 3,
              maxLength: 100,
              hint: 'Ex: Développeur Senior'),
          const SizedBox(height: 10),
          AuthTextField(
              label: 'Entreprise',
              controller: exp['company']!,
              prefixIcon: Icons.business_outlined,
              hint: "Nom de l'entreprise"),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => _pickDate(exp['start_date']!),
                  child: AbsorbPointer(
                    child: AuthTextField(
                        label: 'Date début',
                        controller: exp['start_date']!,
                        prefixIcon: Icons.calendar_today_outlined,
                        hint: 'Sélectionner'),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GestureDetector(
                  onTap: () => _pickDate(exp['end_date']!),
                  child: AbsorbPointer(
                    child: AuthTextField(
                        label: 'Date fin',
                        controller: exp['end_date']!,
                        prefixIcon: Icons.calendar_today_outlined,
                        hint: 'Présent'),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          AuthTextField(
              label: 'Description',
              controller: exp['description']!,
              prefixIcon: Icons.description_outlined,
              // Grandit avec le texte (2 à 8 lignes, puis défile), limite
              // et compteur comme la bio.
              minLines: 2,
              maxLines: 8,
              maxLength: 500,
              hint: 'Décrivez vos responsabilités...'),
        ],
      ),
    );
  }

  Widget _buildEducationCard(
    ColorScheme colors,
    int index,
    Map<String, TextEditingController> edu,
  ) {
    const accent = Color(0xFF8B5CF6);

    // Champ de choix (école, diplôme, domaine) : un tap ouvre une feuille
    // avec recherche + liste. La liste reste affichée clavier fermé (un tap
    // hors du champ ou un défilement ferme le clavier sans perdre la liste,
    // contrairement à l'ancien Autocomplete), et on peut saisir une valeur
    // absente de la liste. La croix efface le choix.
    Widget buildStyledAutocomplete({
      required String label,
      required IconData icon,
      required List<String> options,
      required TextEditingController controller,
      String? hint,
    }) {
      return ValueListenableBuilder<TextEditingValue>(
        valueListenable: controller,
        builder: (context, value, _) {
          final hasValue = value.text.trim().isNotEmpty;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: hasValue ? KartType.label : KartType.body,
                  color: colors.onSurface.withValues(alpha: 0.65),
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 8),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () async {
                    FocusScope.of(context).unfocus();
                    final picked = await _OptionPickerSheet.show(
                      context,
                      title: label,
                      options: options,
                      initial: value.text,
                      icon: icon,
                      accent: accent,
                    );
                    if (picked != null) controller.text = picked;
                  },
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(14, 2, 4, 2),
                    decoration: BoxDecoration(
                      color: colors.onSurface.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: hasValue
                            ? colors.onSurface.withValues(alpha: 0.15)
                            : colors.onSurface.withValues(alpha: 0.08),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          icon,
                          size: 20,
                          color: hasValue
                              ? accent
                              : colors.onSurface.withValues(alpha: 0.4),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            child: Text(
                              hasValue
                                  ? value.text
                                  : (hint ?? 'Sélectionner ou saisir'),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: hasValue
                                    ? colors.onSurface
                                    : colors.onSurface.withValues(alpha: 0.65),
                                fontSize: KartType.body,
                                fontWeight: hasValue
                                    ? FontWeight.w500
                                    : FontWeight.w400,
                              ),
                            ),
                          ),
                        ),
                        if (hasValue)
                          IconButton(
                            tooltip: 'Effacer',
                            icon: Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: colors.onSurface.withValues(alpha: 0.5),
                            ),
                            onPressed: controller.clear,
                          )
                        else
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 22,
                              color: colors.onSurface.withValues(alpha: 0.3),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      );
    }

    // Plus de carte (fond + bordure) : cf. commentaire de
    // ProfilePage._buildSection / _buildExperienceCard ci-dessus.
    return Padding(
      padding: EdgeInsets.only(top: index > 0 ? 24 : 0, bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (index > 0) ...[
            Divider(color: colors.onSurface.withValues(alpha: 0.08)),
            const SizedBox(height: 12),
          ],
          // HEADER — pas de titre sur la première : la section porte déjà
          // "Formation" juste au-dessus (titre en double sinon).
          Row(
            children: [
              if (index > 0) ...[
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        accent.withValues(alpha: 0.15),
                        accent.withValues(alpha: 0.05),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.school_outlined,
                      size: 18, color: accent),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: index == 0
                    ? const SizedBox.shrink()
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Formation ${index + 1}',
                            style: const TextStyle(
                              fontSize: KartType.body,
                              fontWeight: FontWeight.w600,
                              color: accent,
                            ),
                          ),
                          Text(
                            'Parcours académique',
                            style: TextStyle(
                              fontSize: KartType.label,
                              color: colors.onSurface.withValues(alpha: 0.65),
                            ),
                          ),
                        ],
                      ),
              ),
              GestureDetector(
                onTap: () => _removeEducation(index),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.red.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Colors.red.withValues(alpha: 0.15),
                    ),
                  ),
                  child: const Icon(Icons.delete_outline,
                      size: 16, color: Colors.red),
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // ÉCOLE / UNIVERSITÉ
          buildStyledAutocomplete(
            label: 'École / Université',
            icon: Icons.school_outlined,
            options: _schools,
            controller: edu['school']!,
            hint: 'Ex: UCAD, ESMT, Harvard...',
          ),

          const SizedBox(height: 16),

          // DIPLOME
          buildStyledAutocomplete(
            label: 'Diplôme',
            icon: Icons.workspace_premium_outlined,
            options: _degrees,
            controller: edu['degree']!,
            hint: 'Ex: Master, Licence, MBA...',
          ),

          const SizedBox(height: 16),

          // DOMAINE
          buildStyledAutocomplete(
            label: 'Domaine d\'études',
            icon: Icons.category_outlined,
            options: _fields,
            controller: edu['field']!,
            hint: 'Ex: Informatique, Finance...',
          ),

          const SizedBox(height: 16),

          // ANNEES
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => _pickYear(edu['start_year']!),
                  child: AbsorbPointer(
                    child: AuthTextField(
                      label: 'Année début',
                      controller: edu['start_year']!,
                      prefixIcon: Icons.calendar_today_outlined,
                      hint: 'Ex: 2020',
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Icon(
                  Icons.arrow_forward_rounded,
                  size: 16,
                  color: colors.onSurface.withValues(alpha: 0.25),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  onTap: () => _pickYear(edu['end_year']!),
                  child: AbsorbPointer(
                    child: AuthTextField(
                      label: 'Année fin',
                      controller: edu['end_year']!,
                      prefixIcon: Icons.calendar_today_outlined,
                      hint: 'Ex: 2024',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(
    ColorScheme colors,
    IconData icon,
    String title, {
    Widget? trailing,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFF3B82F6).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 16, color: const Color(0xFF3B82F6)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
                fontFamily: KartType.titles,
                fontSize: KartType.cardTitle,
                fontWeight: FontWeight.w600,
                color: colors.onSurface),
          ),
        ),
        if (trailing != null) trailing,
      ],
    );
  }

  Widget _buildAddButton(VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFF3B82F6).withValues(alpha: 0.1),
          borderRadius: KartButtons.borderRadius,
          border: Border.fromBorderSide(
              KartButtons.outline(KartTokens.of(context))),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.add_rounded, size: 16, color: Color(0xFF3B82F6)),
            SizedBox(width: 4),
            Text(
              'Ajouter',
              style: TextStyle(
                  fontSize: KartType.label,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF3B82F6)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(
    ColorScheme colors,
    String title,
    String subtitle,
    IconData icon,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.onSurface.withValues(alpha: 0.02),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.onSurface.withValues(alpha: 0.06)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: colors.onSurface.withValues(alpha: 0.25)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                      fontSize: KartType.secondary,
                      fontWeight: FontWeight.w600,
                      color: colors.onSurface.withValues(alpha: 0.65)),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                      fontSize: KartType.label,
                      color: colors.onSurface.withValues(alpha: 0.65)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAlert(String message, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                  color: color, fontSize: KartType.secondary, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  /// Désactiver la carte demande une confirmation ; l'activer, non.
  Future<void> _setPublic(bool value) async {
    if (!value && !await confirmCardDeactivation(context)) return;
    if (mounted) setState(() => _isPublic = value);
  }

  /// [onChanged] null : interrupteur grisé. [subtitle] : précision sous le
  /// titre.
  Widget _buildPremiumSwitch({
    Key? key,
    required String title,
    String? subtitle,
    required bool value,
    required ValueChanged<bool>? onChanged,
  }) {
    final colors = Theme.of(context).colorScheme;
    // Réglage indisponible : toute la ligne est atténuée, pour qu'on ne la
    // confonde pas avec un interrupteur simplement désactivé.
    return Opacity(
      key: key,
      opacity: onChanged == null ? 0.5 : 1,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: value
              ? const Color(0xFF3B82F6).withValues(alpha: 0.08)
              : colors.onSurface.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: value
                ? const Color(0xFF3B82F6).withValues(alpha: 0.2)
                : colors.onSurface.withValues(alpha: 0.06),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: value ? KartTokens.textColor(context, const Color(0xFF3B82F6)) : colors.onSurface.withValues(alpha: 0.65),
                      fontSize: KartType.secondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: colors.onSurface.withValues(alpha: 0.65),
                        fontSize: KartType.label,
                        height: 1.35,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Transform.scale(
              scale: 0.85,
              child: Switch.adaptive(
                value: value,
                onChanged: onChanged,
                inactiveThumbColor: colors.onSurface.withValues(alpha: 0.4),
                inactiveTrackColor: colors.onSurface.withValues(alpha: 0.15),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Feuille de choix d'une valeur (école, diplôme, domaine) : recherche en
/// haut, liste filtrée en dessous. Le clavier se ferme au défilement ou au
/// tap hors du champ sans faire disparaître la liste. Une valeur absente de
/// la liste peut être utilisée telle quelle.
class _OptionPickerSheet extends StatefulWidget {
  final String title;
  final List<String> options;
  final String initial;
  final IconData icon;
  final Color accent;

  const _OptionPickerSheet({
    required this.title,
    required this.options,
    required this.initial,
    required this.icon,
    required this.accent,
  });

  static Future<String?> show(
    BuildContext context, {
    required String title,
    required List<String> options,
    required String initial,
    required IconData icon,
    required Color accent,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _OptionPickerSheet(
        title: title,
        options: options,
        initial: initial,
        icon: icon,
        accent: accent,
      ),
    );
  }

  @override
  State<_OptionPickerSheet> createState() => _OptionPickerSheetState();
}

class _OptionPickerSheetState extends State<_OptionPickerSheet> {
  late final _query = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = KartTokens.of(context);
    final colors = Theme.of(context).colorScheme;
    final q = _query.text.trim();
    final filtered = q.isEmpty
        ? widget.options
        : widget.options
            .where((o) => o.toLowerCase().contains(q.toLowerCase()))
            .toList();
    final canUseTyped = q.isNotEmpty &&
        !widget.options.any((o) => o.toLowerCase() == q.toLowerCase());

    return GestureDetector(
      // Tap hors du champ de recherche : ferme le clavier, la liste reste.
      onTap: () => FocusScope.of(context).unfocus(),
      child: GlassSheet(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.8,
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: colors.onSurface.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: TextStyle(
                        fontFamily: KartType.titles,
                        color: t.textPrimary,
                        fontSize: KartType.sectionTitle,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Fermer',
                    icon: Icon(Icons.close_rounded, color: t.textSecondary),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _query,
                autofocus: true,
                textInputAction: TextInputAction.done,
                onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
                onChanged: (_) => setState(() {}),
                onSubmitted: (v) {
                  if (v.trim().isNotEmpty) Navigator.pop(context, v.trim());
                },
                cursorColor: widget.accent,
                decoration: InputDecoration(
                  hintText: 'Rechercher ou saisir',
                  prefixIcon: Icon(Icons.search_rounded, color: t.textSecondary),
                  suffixIcon: q.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Effacer la recherche',
                          icon: Icon(Icons.close_rounded,
                              size: 18, color: t.textSecondary),
                          onPressed: () => setState(_query.clear),
                        ),
                  filled: true,
                  fillColor: t.softFill,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.only(
                  bottom: MediaQuery.of(context).viewInsets.bottom + 24,
                ),
                children: [
                  if (canUseTyped)
                    ListTile(
                      leading: Icon(Icons.add_rounded, color: widget.accent),
                      title: Text(
                        'Utiliser « $q »',
                        style: TextStyle(
                          color: widget.accent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onTap: () => Navigator.pop(context, q),
                    ),
                  for (final option in filtered)
                    ListTile(
                      leading: Icon(widget.icon,
                          size: 20,
                          color: widget.accent.withValues(alpha: 0.7)),
                      title: Text(
                        option,
                        style: TextStyle(color: t.textPrimary, fontSize: KartType.body),
                      ),
                      trailing: option == widget.initial
                          ? Icon(Icons.check_rounded, color: widget.accent)
                          : null,
                      onTap: () => Navigator.pop(context, option),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}
