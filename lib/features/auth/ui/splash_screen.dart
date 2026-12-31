import '../../../core/theme/kart_type.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'dart:math' as math;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/auth_provider.dart';
import '../../contacts/providers/highlight_provider.dart';
import '../../digital_card/providers/card_provider.dart';

// Import destinations so we can use a custom animated transition
import 'login_page.dart';
import '../../navigation/home_shell.dart';
import '../../plans/ui/plan_selection_page.dart';
import '../../../shared/widgets/fit_words_text.dart';

/// Angle du balancement du cordon entier. Il s'amorce avec l'arrivée du
/// badge : pendant la descente d'entrée il n'oscille pas encore.
double _lanyardAngle(Animation<double> swing, Animation<double> appear) =>
    swing.value * appear.value.clamp(0.0, 1.0);

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _cardAnimation;
  late Animation<double> _fadeAnimation;
  late Animation<double> _glowAnimation;

  // Contrôleur séparé, en boucle : _animationController ne joue qu'une
  // fois (0 → 1 puis s'arrête), donc passer directement sa valeur au
  // loader figeait les 3 points au lieu de les faire tourner.
  late final AnimationController _loaderController;

  // Balancement du cordon ENTIER : le segment fixe du haut de l'écran et le
  // bloc cordon + mousqueton + carte pivotent ensemble, d'un seul corps
  // rigide, autour du même point (le haut de l'écran) — un vrai cordon
  // accroché au sommet, pas seulement sa partie basse. Le contrôleur vit
  // donc ici, au niveau de l'écran, et non plus dans la carte.
  late final AnimationController _swingController;
  late final Animation<double> _swingAnimation;

  // Hauteur du segment fixe = distance entre le haut de l'écran (le pivot)
  // et le haut du bloc cordon + carte. Mesurée par le LayoutBuilder du
  // segment fixe, pour que le bloc pivote autour du même point que lui.
  final ValueNotifier<double> _fillerHeight = ValueNotifier<double>(0);

  // La grande animation façon "intro de marque" n'a de sens qu'au tout
  // premier lancement après installation. Le système d'exploitation tue le
  // process Flutter en arrière-plan bien plus souvent qu'on ne le pense
  // (Android avec l'optimisation de batterie, RAM limitée, mode debug...) —
  // à chaque fois, main() redémarre et ce splash se rejoue en entier. Sans
  // ce flag, ces 3,8s redevenaient un pur délai artificiel à chaque retour
  // dans l'app, alors que l'init de l'auth, elle, est quasi instantanée dès
  // qu'un token est déjà en cache.
  static const _hasShownIntroKey = 'has_shown_full_splash_intro';

  @override
  void initState() {
    super.initState();
    // Durée par défaut (premier lancement) — potentiellement raccourcie
    // juste avant de lancer l'animation, cf. _prepareAndStart(). Les
    // courbes ci-dessous sont des Interval(0..1) relatifs à cette durée,
    // donc la raccourcir rejoue la même chorégraphie, juste plus vite.
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 3800),
      vsync: this,
    );

    // La carte KART apparaît en premier, façon "pop" doux
    _cardAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.0, 0.4, curve: Curves.easeOutBack),
      ),
    );

    // Fade-in du wordmark et du tagline
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.32, 0.62, curve: Curves.easeOut),
      ),
    );

    // Glow coloré derrière la carte
    _glowAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.0, 0.7, curve: Curves.easeInOut),
      ),
    );

    _loaderController = AnimationController(
      duration: const Duration(milliseconds: 1100),
      vsync: this,
    )..repeat();

    // Un aller simple en 1,5s : le splash ne dure que 2,6 à 3,8s, un
    // balancement plus lent ne se voyait quasiment pas.
    _swingController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);

    // ±0,045 rad (~2,6°) autour du haut de l'écran : sur un téléphone de
    // 844pt, ~8px de débattement latéral à la jonction, ~15px au mousqueton
    // et ~30px au bas de la carte.
    _swingAnimation = Tween<double>(begin: -0.045, end: 0.045).animate(
      CurvedAnimation(parent: _swingController, curve: Curves.easeInOutSine),
    );

    // When the splash animation completes, wait for auth initialization then navigate
    _animationController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _navigateAfterInit();
      }
    });

    _prepareAndStart();
  }

  Future<void> _prepareAndStart() async {
    final prefs = await SharedPreferences.getInstance();
    final alreadyShownIntro = prefs.getBool(_hasShownIntroKey) ?? false;

    if (alreadyShownIntro) {
      // Un simple flash de marque, pas toute l'intro — cf. commentaire sur
      // _hasShownIntroKey. 2600ms (pas 900, ni 1600 : encore insuffisant
      // d'après le retour produit) : le nom de la personne connectée ne
      // s'affiche qu'une fois /me résolu (après le tout début de l'anim),
      // il fallait largement plus de marge pour avoir le temps de le lire.
      _animationController.duration = const Duration(milliseconds: 2600);
    } else {
      await prefs.setBool(_hasShownIntroKey, true);
    }

    if (!mounted) return;
    _animationController.forward();
  }

  Future<void> _navigateAfterInit() async {
    final auth = context.read<AuthProvider>();

    // Attendre que l'auth provider ait terminé son initialisation
    await auth.waitForInit();

    // Précharge la carte + les highlights PENDANT le splash plutôt que
    // d'attendre l'arrivée sur "Ma carte" pour les demander — remonté côté
    // produit : à chaque retour dans l'app, "Ma carte" affichait son propre
    // loader juste après celui du splash, alors que ce temps d'attente
    // (nom affiché encore quelques centaines de ms, transition de
    // navigation) peut déjà servir à précharger ces données. Volontairement
    // PAS attendu (fire-and-forget) : il ne s'agit que de préchauffer le
    // cache des providers, pas de retarder l'entrée dans l'app si le réseau
    // est lent — MyDigitalCardPage affichera son loader normalement si ce
    // n'est pas encore prêt à son tour (cf. son propre initState()).
    if (auth.isAuthenticated) {
      _preloadHomeData();
    }

    // Remonté côté produit : sur une connexion lente, waitForInit() peut ne
    // résoudre qu'APRÈS la fin de l'animation du splash (déjà écoulée à ce
    // stade, cf. AnimationStatus.completed qui déclenche cette méthode) —
    // le nom de la personne connectée, affiché dès que auth.user devient
    // non-null, n'avait alors que 150ms à l'écran avant de basculer dans
    // l'app. Porté à 900ms pour laisser le temps de le lire, quelle que
    // soit la vitesse du réseau (sur une connexion rapide, le nom est déjà
    // visible depuis un moment à ce point — ce délai ne fait qu'ajouter un
    // peu de respiration, jamais de sensation de lenteur perceptible).
    await Future.delayed(const Duration(milliseconds: 900));

    if (!mounted) return;

    debugPrint(
        '🔐 Auth state after init: isAuthenticated=${auth.isAuthenticated}, user=${auth.user?.email}');

    final prefs = await SharedPreferences.getInstance();
    final pendingPlanSlug = prefs.getString('pending_plan_slug');

    if (!mounted) return;

    if (auth.isAuthenticated &&
        pendingPlanSlug != null &&
        pendingPlanSlug.isNotEmpty) {
      Navigator.of(context).pushReplacement(
        _createRoute(const PlanSelectionPage()),
      );
      return;
    }

    final Widget destinationPage =
        auth.isAuthenticated ? const HomeShell() : const LoginPage();

    Navigator.of(context).pushReplacement(_createRoute(destinationPage));
  }

  /// Fire-and-forget : ne bloque jamais la navigation, juste un
  /// préchauffage. idle uniquement — si un autre écran (ou un précédent
  /// appel) a déjà déclenché ce chargement, inutile de le relancer par-
  /// dessus (cf. MyDigitalCardPage.initState(), qui applique la même garde
  /// dans l'autre sens pour ne jamais re-déclencher ce que ceci a déjà mis
  /// en route).
  void _preloadHomeData() {
    final cardProvider = context.read<CardProvider>();
    final highlightProvider = context.read<HighlightProvider>();

    if (cardProvider.status != CardStatus.idle) return;

    cardProvider.loadCardSummary().then((_) {
      if (cardProvider.status != CardStatus.hasCard) return;
      cardProvider.loadMyCardQr();
      highlightProvider.loadHighlights();
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    _loaderController.dispose();
    _swingController.dispose();
    _fillerHeight.dispose();
    super.dispose();
  }

  // Helper that creates a subtle, modern transition: fade + slight slide + tiny scale
  Route _createRoute(Widget page) {
    return PageRouteBuilder(
      settings: RouteSettings(name: page.runtimeType.toString()),
      transitionDuration: const Duration(milliseconds: 520),
      reverseTransitionDuration: const Duration(milliseconds: 380),
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        // Simpler, smoother: fade in while sliding upward a tiny bit
        final curved =
            CurvedAnimation(parent: animation, curve: Curves.easeInOut);
        final fade = Tween<double>(begin: 0.0, end: 1.0).animate(
            CurvedAnimation(
                parent: animation,
                curve: const Interval(0.0, 1.0, curve: Curves.easeInOut)));
        final slide =
            Tween<Offset>(begin: const Offset(0, 0.03), end: Offset.zero)
                .animate(curved);

        return FadeTransition(
          opacity: fade,
          child: SlideTransition(
            position: slide,
            child: child,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // La CARTE reste noire dans les deux modes — c'est l'objet KART
    // lui-même (cf. visuel de référence) — mais la scène autour suit le
    // thème du téléphone : fond clair et texte sombre en mode clair.
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final foreground = isDark ? Colors.white : const Color(0xFF0B0B0F);

    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF07070A) : const Color(0xFFF4F5F7),
      // LayoutBuilder ici (pas plus bas) : capture la hauteur TOTALE de
      // l'écran avant que quoi que ce soit (Column, SafeArea) ne la
      // recontraigne ou ne l'agrandisse à l'infini pour son enfant non
      // flexible (cf. plus bas) — c'est cette valeur, prise à la source,
      // qui borne ensuite le FittedBox de façon fiable.
      body: LayoutBuilder(
        builder: (context, outerConstraints) {
          // ClipRect : le cordon déborde volontairement au-dessus de sa zone (cf.
          // _LanyardStrapFiller.head) pour couvrir le coin de son bord haut
          // incliné. Sans ce clip, ce débord se peignait PAR-DESSUS le
          // bandeau "hors ligne" posé juste au-dessus du splash (cf.
          // OfflineBanner, main.dart) et masquait son texte — avec, le
          // cordon démarre sous le bandeau, qui reste entièrement lisible.
          return ClipRect(
            child: Stack(
              children: [
                // Le segment de cordon libre déborde volontairement hors de
                // la SafeArea (remonté côté produit : le cordon s'arrêtait
                // encore net juste sous la barre de statut) — un vrai cordon
                // de badge continue derrière le cou, jusqu'au bord de l'écran,
                // pas juste jusqu'au bord de la zone sûre. Sans risque pour la
                // lisibilité : icônes de la barre de statut sur les bords,
                // cordon étroit (46) et centré, aucun chevauchement.
                Column(
                  children: [
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final height = constraints.maxHeight;
                          if (_fillerHeight.value != height) {
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (mounted) _fillerHeight.value = height;
                            });
                          }
                          return AnimatedBuilder(
                            animation: Listenable.merge(
                                [_swingAnimation, _cardAnimation]),
                            // Pivot : le haut de l'écran, donc le haut de ce
                            // segment.
                            builder: (context, child) => Transform.rotate(
                              angle: _lanyardAngle(
                                  _swingAnimation, _cardAnimation),
                              alignment: Alignment.topCenter,
                              child: child,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: const [_LanyardStrapFiller()],
                            ),
                          );
                        },
                      ),
                    ),
                    // ConstrainedBox EN DEHORS de SafeArea (pas dedans) :
                    // un Column donne à son enfant NON flexible une hauteur
                    // maximale INFINIE sur l'axe principal (c'est ce qui lui
                    // permet de calculer combien il reste pour Expanded) —
                    // sans le recontraindre nous-mêmes ici, le FittedBox
                    // scaleDown ne voit jamais de limite et ne se réduit
                    // donc plus jamais, d'où l'overflow RenderFlex déjà
                    // constaté une fois avec ce Column. En la mettant à
                    // l'extérieur de SafeArea, celle-ci retire ensuite
                    // elle-même son propre inset bas (encoche/barre de
                    // geste) de cette valeur déjà bornée, sans qu'on ait à
                    // le recalculer à la main.
                    ConstrainedBox(
                      constraints:
                          BoxConstraints(maxHeight: outerConstraints.maxHeight),
                      // top: false — seul le bas doit encore être respecté
                      // ici, le haut est géré par le cordon libre juste
                      // au-dessus (qui, lui, déborde volontairement de la
                      // zone sûre).
                      child: SafeArea(
                        top: false,
                        // FittedBox(scaleDown) : sur un écran court (fenêtre
                        // web redimensionnée, petit téléphone en paysage),
                        // la colonne cordon + carte + wordmark + tagline
                        // dépassait la hauteur disponible et déclenchait un
                        // RenderFlex overflow. Elle se réduit
                        // proportionnellement au lieu d'être coupée — même
                        // parade que la card JobMatch. mainAxisSize.min est
                        // indispensable ici : sans lui, la colonne réclame
                        // une hauteur infinie dans le FittedBox.
                        child: Padding(
                          // Seulement en bas désormais (pas en haut) : ce padding
                          // de 16 en haut créait un vrai décalage visible — un
                          // interstice net entre le cordon (segment libre juste
                          // au-dessus) et le motif "KART" du segment fixe, signalé
                          // comme "le cordon est coupé" sur un appareil réel
                          // (surtout visible en mode clair, où l'interstice tranche
                          // en blanc au milieu du cordon noir).
                          padding: const EdgeInsets.only(bottom: 16),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                // Carte KART suspendue à son cordon (cf. visuel de
                                // référence fourni) : carte noire mate, marque en haut à
                                // droite, nom de la personne connectée en bas à gauche.
                                _SplashKartCard(
                                  isDark: isDark,
                                  appear: _cardAnimation,
                                  glow: _glowAnimation,
                                  swing: _swingAnimation,
                                  fillerHeight: _fillerHeight,
                                ),

                                // Ni wordmark ni trait décoratif sous la carte : le
                                // nom de la marque est déjà sur la carte ET sur le
                                // cordon, le réécrire en grand juste en dessous
                                // faisait triplon et éloignait du visuel de
                                // référence, qui ne montre que le porte-badge.
                                const SizedBox(height: 34),

                                FadeTransition(
                                  opacity: _fadeAnimation,
                                  // Largeur bornée : c'est l'élément le plus large de
                                  // la colonne, donc celui qui pilote la réduction du
                                  // FittedBox — sans borne, il touche les deux bords
                                  // sur un téléphone étroit.
                                  child: SizedBox(
                                    width: 250,
                                    child: Text(
                                      'Le réseau qui tient dans une carte.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontFamily: 'Syne',
                                        fontSize: KartType.body,
                                        fontWeight: FontWeight.w600,
                                        color:
                                            foreground.withValues(alpha: 0.55),
                                      ),
                                    ),
                                  ),
                                ),

                                const SizedBox(height: 48),

                                // Loader premium discret
                                FadeTransition(
                                  opacity: _fadeAnimation,
                                  child: SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: AnimatedBuilder(
                                      animation: _loaderController,
                                      builder: (context, _) => CustomPaint(
                                        painter: PremiumLoaderPainter(
                                            _loaderController.value,
                                            foreground),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Carte KART suspendue à son cordon — reprend le visuel de référence
/// fourni côté produit : carte noire mate, marque en haut à droite, nom en
/// bas à gauche, arcs discrets dans l'angle. Les informations sont celles
/// de KART et, si quelqu'un est déjà connecté, les siennes : l'app s'ouvre
/// sur SA carte, pas sur un visuel générique.
class _SplashKartCard extends StatefulWidget {
  /// Le thème n'change pas la carte elle-même (toujours noire) : il sert
  /// uniquement à poser une ombre portée en mode clair, sans laquelle la
  /// carte paraît découpée sur le fond clair.
  final bool isDark;

  /// Entrée du porte-badge (0 → 1, avec le rebond de easeOutBack) et montée
  /// en présence : animent le mousqueton et la carte, JAMAIS le cordon —
  /// celui-ci doit rester exactement raccordé au segment fixe au-dessus.
  final Animation<double> appear;
  final Animation<double> glow;

  /// Balancement (partagé avec le segment fixe du haut, cf.
  /// _SplashScreenState) et hauteur de ce segment, distance jusqu'au pivot.
  final Animation<double> swing;
  final ValueListenable<double> fillerHeight;

  const _SplashKartCard({
    required this.isDark,
    required this.appear,
    required this.glow,
    required this.swing,
    required this.fillerHeight,
  });

  @override
  State<_SplashKartCard> createState() => _SplashKartCardState();
}

// Géométrie de l'attache, partagée entre la carte et l'anneau pour qu'ils
// restent concentriques quoi qu'il arrive.
const double _cardTopInset = 11;
const double _holeSize = 13;
const double _ringSize = 23;
const double _holeCenterY = _cardTopInset + 10;
const double _ringStroke = 2.4;
const double _stemWidth = 5;
const Color _stemColor = Color(0xFF232327);

class _SplashKartCardState extends State<_SplashKartCard>
    with TickerProviderStateMixin {
  // Reflet qui balaie la surface — la carte est noire brillante sur le
  // visuel de référence ; sans ce passage de lumière elle paraît éteinte.
  late final AnimationController _sheenController;

  @override
  void initState() {
    super.initState();
    _sheenController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat(period: const Duration(milliseconds: 5200));
  }

  @override
  void dispose() {
    _sheenController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // watch : l'init de l'auth se termine pendant l'animation du splash —
    // la carte passe alors d'elle-même du libellé KART au nom réel.
    final user = context.watch<AuthProvider>().user;

    final title = user == null ? 'KART' : user.fullName.trim().toUpperCase();
    final subtitle = user?.company?.name.toUpperCase() ??
        'IDENTITÉ PROFESSIONNELLE DIGITALE';
    // Affichait avant l'ID interne (base de données) du compte connecté —
    // une donnée technique jamais destinée à être vue, et qui n'a rien à
    // faire visible publiquement (capture d'écran, épaule furtive...).
    // Remplacé par une mention neutre, sans aucune information exploitable.
    final footer =
        user == null ? 'PRÊTE EN QUELQUES SECONDES' : 'MEMBRE VÉRIFIÉ';

    return AnimatedBuilder(
      animation:
          Listenable.merge([widget.appear, widget.swing, widget.fillerHeight]),
      // Cordon, mousqueton et carte bougent ENSEMBLE, d'un seul bloc rigide,
      // et ce bloc pivote autour du HAUT DE L'ÉCRAN (le même point que le
      // segment fixe au-dessus) : `origin` remonte le pivot de la hauteur de
      // ce segment. La rotation est l'enveloppe EXTÉRIEURE, la descente
      // d'entrée est à l'intérieur : sinon le pivot descendrait avec elle.
      builder: (context, child) => Transform.rotate(
        angle: _lanyardAngle(widget.swing, widget.appear),
        alignment: Alignment.topCenter,
        origin: Offset(0, -widget.fillerHeight.value),
        child: Transform.translate(
          // Entrée : le porte-badge DESCEND et se pose au bout de son cordon
          // (la courbe easeOutBack donne le petit rebond d'arrivée), au lieu
          // d'un simple grossissement sur place.
          offset: Offset(0, -46 * (1 - widget.appear.value)),
          child: child,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Le cordon reste opaque (seuls mousqueton + carte apparaissent en
          // fondu) et déborde de _LanyardStrap.bleed derrière le segment
          // fixe du haut de l'écran : même couleur, donc invisible, mais
          // aucun interstice ne peut s'ouvrir à la jonction quand le bloc
          // descend, rebondit ou se balance.
          const _LanyardStrap(),
          AnimatedBuilder(
            animation: Listenable.merge([widget.appear, widget.glow]),
            builder: (context, child) {
              final t = widget.appear.value;
              return Opacity(
                opacity: t.clamp(0.0, 1.0) * (0.35 + 0.65 * widget.glow.value),
                child: Transform.scale(
                  scale: 0.94 + (0.06 * t),
                  // Ancré sur l'attache : le mousqueton ne se décolle jamais
                  // du cordon pendant le grossissement.
                  alignment: Alignment.topCenter,
                  child: child,
                ),
              );
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const _LanyardClip(),
                // Stack (et non Column) : sur le visuel de référence l'anneau
                // TRAVERSE la perforation, il est donc à cheval sur le bord
                // supérieur de la carte, pas posé au-dessus.
                Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.topCenter,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: _cardTopInset),
                      width: 236,
                      height: 342,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF121214), Color(0xFF050506)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                            color: Colors.white.withValues(alpha: 0.07)),
                        // Deux ombres superposées : une large et très diffuse pour
                        // la profondeur, une courte au contact. Une seule ombre
                        // marquée dessinait une barre grise nette sous la carte
                        // plutôt qu'une ombre portée.
                        boxShadow: widget.isDark
                            ? null
                            : [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.16),
                                  blurRadius: 44,
                                  spreadRadius: -6,
                                  offset: const Offset(0, 22),
                                ),
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.10),
                                  blurRadius: 10,
                                  spreadRadius: -4,
                                  offset: const Offset(0, 5),
                                ),
                              ],
                      ),
                      child: Stack(
                        children: [
                          // Arcs concentriques dans l'angle bas-droit, très peu
                          // contrastés — la texture du visuel de référence.
                          Positioned.fill(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(18),
                              child: CustomPaint(
                                  painter: const _CornerArcsPainter()),
                            ),
                          ),
                          Positioned.fill(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(18),
                              child: AnimatedBuilder(
                                animation: _sheenController,
                                builder: (context, _) => CustomPaint(
                                  painter:
                                      _SheenPainter(_sheenController.value),
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // La perforation n'est plus ici : elle est
                                // positionnée au bord haut de la carte, avec
                                // l'anneau exactement par-dessus (cf. plus bas).
                                Align(
                                  alignment: Alignment.topRight,
                                  child: _KartMark(isConnected: user != null),
                                ),
                                const Spacer(),
                                // AnimatedSwitcher : "KART" -> le vrai nom
                                // arrivait d'un coup dès que /me résolvait,
                                // perçu comme un flash plutôt qu'une apparition —
                                // un fondu de 400ms adoucit ce changement, sur
                                // toute la durée où le nom reste affiché.
                                AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 400),
                                  // Jamais coupé au milieu d'un mot
                                  // (« ABDOULA / YE ») : retour à la ligne
                                  // entre les mots, 2 lignes au plus, la
                                  // taille baisse jusqu'à ce que tout tienne.
                                  child: FitWordsText(
                                    title,
                                    key: ValueKey(title),
                                    maxLines: 2,
                                    // Plancher bas : un mot seul très long
                                    // (18 lettres et plus) doit tenir entier.
                                    minFontSize: 9,
                                    shrinkToMaxLines: true,
                                    style: const TextStyle(
                                      fontFamily: 'Syne',
                                      color: Colors.white,
                                      fontSize: 23,
                                      height: 1.12,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 7),
                                AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 400),
                                  child: Text(
                                    subtitle,
                                    key: ValueKey(subtitle),
                                    // 2 lignes : "IDENTITÉ PROFESSIONNELLE DIGITALE"
                                    // ne tient pas sur une seule à cet
                                    // interlettrage et ressortait tronqué
                                    // ("PROFESSIONNELL…").
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Syne',
                                      color:
                                          Colors.white.withValues(alpha: 0.45),
                                      fontSize: 9.5,
                                      height: 1.5,
                                      fontWeight: FontWeight.w500,
                                      letterSpacing: 1.6,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 22),
                                AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 400),
                                  child: Text(
                                    footer,
                                    key: ValueKey(footer),
                                    style: TextStyle(
                                      fontFamily: 'Syne',
                                      color:
                                          Colors.white.withValues(alpha: 0.3),
                                      fontSize: 8.5,
                                      fontWeight: FontWeight.w500,
                                      letterSpacing: 1.6,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Prolonge la tige du mousqueton jusqu'à l'anneau : sans elle,
                    // il restait ~10px vides entre le bas de la tige et l'anneau
                    // (la carte est décalée de _cardTopInset sous le Stack).
                    // Dessinée avant l'anneau, qui la recouvre.
                    const Positioned(
                      top: -1,
                      child: SizedBox(
                        width: _stemWidth,
                        height: 1 + _holeCenterY - _ringSize / 2 + _ringStroke,
                        child: ColoredBox(color: _stemColor),
                      ),
                    ),
                    // Perforation de la carte, puis anneau EXACTEMENT centré
                    // dessus : c'est ce qui donne l'impression que l'anneau
                    // traverse le trou, au lieu d'être posé au-dessus.
                    // _holeCenterY est partagé par les deux, il ne peut donc pas
                    // y avoir de décalage.
                    Positioned(
                      top: _holeCenterY - _holeSize / 2,
                      child: Container(
                        width: _holeSize,
                        height: _holeSize,
                        decoration: const BoxDecoration(
                          color: Color(0xFF020203),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    Positioned(
                      top: _holeCenterY - _ringSize / 2,
                      child: Container(
                        width: _ringSize,
                        height: _ringSize,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: widget.isDark
                                ? Colors.white.withValues(alpha: 0.5)
                                : Colors.black.withValues(alpha: 0.55),
                            width: _ringStroke,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Segment de cordon qui s'étire du haut de l'écran jusqu'au segment fixe
/// de _LanyardStrap. Même couleur/bordure que ce segment fixe pour que la
/// jonction soit invisible, et mêmes libellés "KART" (cf. _LanyardLabel),
/// empilés depuis le BAS : le pas est donc identique sur tout le cordon,
/// jonction comprise, quelle que soit la hauteur de ce segment (variable
/// selon l'écran) — un seul libellé centré dans une hauteur libre laissait
/// des écarts inégaux avec ceux du segment fixe.
class _LanyardStrapFiller extends StatelessWidget {
  const _LanyardStrapFiller();

  /// Hauteur dont le segment déborde AU-DESSUS de l'écran : il pivote autour
  /// du haut de l'écran avec le reste du cordon, et son bord supérieur
  /// incliné laisserait sinon apparaître un coin clair (~1px) sous la barre
  /// de statut.
  static const double head = 40;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 46,
      child: Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: -head,
            left: 0,
            right: 0,
            bottom: 0,
            child: DecoratedBox(
              // Couleur unie (pas de dégradé) : un dégradé calculé par widget
              // recommence à zéro à chaque Container — avec ce segment et
              // _LanyardStrap juste en dessous DEUX widgets distincts, leurs
              // dégradés respectifs ne se raccordaient jamais en un point
              // commun, ce qui créait une vraie cassure de luminosité
              // visible à la jonction ("le cordon est coupé"). Une couleur
              // unie élimine le risque quel que soit le découpage.
              decoration: BoxDecoration(
                color: const Color(0xFF0E0E11),
                border: Border.symmetric(
                  vertical: BorderSide(
                    color: Colors.white.withValues(alpha: 0.07),
                  ),
                ),
              ),
            ),
          ),
          // Libellés alignés sur le bas, rognés en haut : le cordon
          // continue au-delà de l'écran (ou sous le bandeau "hors ligne"),
          // un libellé coupé en haut est donc naturel.
          ClipRect(
            child: LayoutBuilder(
              builder: (context, constraints) {
                // Nombre volontairement large (le plus petit pas possible
                // est bien supérieur à 50px) : l'excédent est rogné.
                final count = (constraints.maxHeight / 50).ceil() + 1;
                return OverflowBox(
                  alignment: Alignment.bottomCenter,
                  minHeight: 0,
                  maxHeight: double.infinity,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(
                      count,
                      (_) => const _LanyardLabel(),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Un libellé "KART" du cordon : la même brique pour le segment du haut et
/// le segment fixe, donc le même pas partout.
class _LanyardLabel extends StatelessWidget {
  const _LanyardLabel();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: RotatedBox(
        quarterTurns: 3,
        child: Text(
          'KART',
          style: TextStyle(
            fontFamily: 'Syne',
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 3,
            color: Colors.white.withValues(alpha: 0.62),
          ),
        ),
      ),
    );
  }
}

/// Cordon au-dessus du mousqueton, avec le nom de la marque répété dessus
/// comme sur le visuel de référence.
class _LanyardStrap extends StatelessWidget {
  const _LanyardStrap();

  /// Hauteur dont le cordon déborde au-dessus de lui-même, derrière le
  /// segment fixe : couvre le rebond d'arrivée (jusqu'à ~5px) et le bord
  /// commun des deux segments, qui, tourné par le balancement, est
  /// anti-crénelé et laisserait sinon un fil clair. Le segment fixe et le
  /// cordon pivotent d'un seul corps autour du même point : aucun décalage
  /// latéral entre eux.
  static const double bleed = 10;

  @override
  Widget build(BuildContext context) {
    // Couleur unie, comme _LanyardStrapFiller juste au-dessus — même raison :
    // un dégradé par widget ne se raccorde jamais avec celui du voisin à la
    // jonction des deux segments.
    final decoration = BoxDecoration(
      color: const Color(0xFF0E0E11),
      border: Border.symmetric(
        vertical: BorderSide(
          color: Colors.white.withValues(alpha: 0.07),
        ),
      ),
    );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // UN SEUL rectangle pour le fond, débordement compris : deux boîtes
        // adjacentes (débord + cordon) partageaient un bord sur une position
        // fractionnaire, dont l'anti-crénelage laissait un fil clair.
        Positioned(
          top: -bleed,
          left: 0,
          right: 0,
          bottom: 0,
          child: DecoratedBox(decoration: decoration),
        ),
        // AUCUNE hauteur fixe ici, et mainAxisSize.min : la sangle est
        // dimensionnée PAR son texte. Une hauteur en dur calée à la main
        // débordait dès que la police réelle (Syne) rendait les libellés
        // tournés plus hauts que dans mes essais — RenderFlex overflow
        // visible sur l'appareil mais pas en test, faute de la vraie police.
        SizedBox(
          width: 46,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(2, (_) => const _LanyardLabel()),
          ),
        ),
      ],
    );
  }
}

/// Mousqueton : le corps métallique, puis la tige qui descend vers l'anneau
/// (lequel traverse la perforation, cf. _SplashKartCard).
class _LanyardClip extends StatelessWidget {
  const _LanyardClip();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 28,
          height: 14,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF2E2E33), Color(0xFF141417)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            borderRadius: BorderRadius.circular(3),
            border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
          ),
        ),
        Container(
          width: _stemWidth,
          height: 9,
          color: _stemColor,
        ),
      ],
    );
  }
}

/// Marque KART en haut à droite de la carte, dans sa pastille, à la place
/// du disque rayé du visuel de référence (qui est le logo d'une autre
/// marque). Le titre de la carte affiche "KART" tant que personne n'est
/// connecté, puis bascule sur le nom de la personne une fois l'auth
/// résolue (cf. AnimatedSwitcher plus bas) — la marque "KART" disparaît
/// alors du reste de la carte. Pour ne pas la perdre complètement, la
/// pastille affiche donc "K" (compact, pas redondant avec le titre "KART"
/// encore visible) avant connexion, puis "KART" en toutes lettres une fois
/// connecté.
class _KartMark extends StatelessWidget {
  const _KartMark({required this.isConnected});

  final bool isConnected;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      height: 34,
      width: isConnected ? null : 34,
      padding: isConnected
          ? const EdgeInsets.symmetric(horizontal: 10)
          : EdgeInsets.zero,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
      ),
      // Center(widthFactor/heightFactor: 1) plutôt que Container.alignment :
      // avec une largeur libre (cas "KART"), Container.alignment s'étend à
      // toute la largeur disponible dès que l'axe est borné (même non
      // serré) — c'est exactement ce qui arrive ici, la pastille reçoit une
      // largeur "libre mais bornée" par la carte qui la contient. Les
      // facteurs forcent le repli sur la taille du texte dans tous les cas.
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          isConnected ? 'KART' : 'K',
          style: TextStyle(
            fontFamily: 'Syne',
            fontSize: isConnected ? 14 : 22,
            height: 1,
            fontWeight: FontWeight.w800,
            letterSpacing: isConnected ? 0.5 : 0,
            color: const Color(0xFF07070A),
          ),
        ),
      ),
    );
  }
}

/// Reflet diagonal qui traverse la carte, puis disparaît jusqu'au passage
/// suivant. Donne à la surface noire l'aspect brillant du visuel de
/// référence — sans lui, la carte paraît complètement éteinte à l'écran.
class _SheenPainter extends CustomPainter {
  /// 0 → 1 sur la durée d'un passage.
  final double progress;

  const _SheenPainter(this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    // La bande part hors cadre à gauche et sort à droite : la largeur
    // parcourue vaut donc deux fois celle de la carte.
    final travel = size.width * 2;
    final x = -size.width * 0.5 + travel * progress;

    // Atténuation aux extrémités : le reflet naît et meurt en douceur au
    // lieu d'apparaître d'un bloc au bord de la carte.
    final fade = (1 - (progress - 0.5).abs() * 2).clamp(0.0, 1.0);
    if (fade <= 0) return;

    canvas.save();
    // Bande inclinée, comme une lumière rasante.
    canvas.translate(x, 0);
    canvas.rotate(-0.38);

    final bandWidth = size.width * 0.42;
    final rect = Rect.fromLTWH(
      -bandWidth / 2,
      -size.height,
      bandWidth,
      size.height * 3,
    );

    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          Colors.white.withValues(alpha: 0),
          Colors.white.withValues(alpha: 0.07 * fade),
          Colors.white.withValues(alpha: 0),
        ],
      ).createShader(rect);

    canvas.drawRect(rect, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SheenPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// Arcs concentriques très discrets dans l'angle bas-droit de la carte.
class _CornerArcsPainter extends CustomPainter {
  const _CornerArcsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..color = Colors.white.withValues(alpha: 0.045);

    final center = Offset(size.width * 1.1, size.height * 1.12);
    for (var i = 1; i <= 4; i++) {
      canvas.drawCircle(center, size.width * 0.13 * i, paint);
    }
  }

  @override
  bool shouldRepaint(_CornerArcsPainter oldDelegate) => false;
}

/// Premium subtle loader painter
class PremiumLoaderPainter extends CustomPainter {
  final double progress;
  final Color color;

  PremiumLoaderPainter(this.progress, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.5)
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    // Draw subtle rotating dots instead of arc for premium feel
    final angle = progress * 2 * 3.14159;

    // Three dots rotating
    for (int i = 0; i < 3; i++) {
      final dotAngle = angle + (i * 2 * 3.14159 / 3);
      final dotX = center.dx + radius * 0.8 * math.cos(dotAngle);
      final dotY = center.dy + radius * 0.8 * math.sin(dotAngle);

      canvas.drawCircle(
        Offset(dotX, dotY),
        1.2,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(PremiumLoaderPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}
