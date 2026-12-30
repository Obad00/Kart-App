import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../shared/widgets/app_loader.dart';
import '../../../shared/widgets/glass_app_bar.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/company_event_summary.dart';
import '../services/company_community_service.dart';
import 'company_event_participants_page.dart';
import '../../../core/theme/kart_type.dart';

const _themeBlue = Color(0xFF3B82F6);

/// "Voir tout" de la section "Ma communauté" d'Explorer — la liste
/// complète des événements de l'entreprise, plus les employés qui lui sont
/// rattachés ("toute personne rattachée à cette entreprise", cf. demande
/// produit). Même charpente Scaffold+GlassAppBar que CompanyDetailPage.
class CompanyEventsListPage extends StatefulWidget {
  const CompanyEventsListPage({super.key});

  @override
  State<CompanyEventsListPage> createState() => _CompanyEventsListPageState();
}

class _CompanyEventsListPageState extends State<CompanyEventsListPage> {
  final _service = CompanyCommunityService();
  List<CompanyEventSummary> _events = [];
  List<Map<String, dynamic>> _employees = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);

    // Chargés indépendamment : un compte owner/admin sans le plan
    // enterprise peut voir ses événements sans jamais avoir accès à
    // /company/employees (403 silencieux, section employés juste omise).
    final events = await _service.fetchEvents().catchError((_) => <CompanyEventSummary>[]);
    final employees =
        await _service.fetchEmployees().catchError((_) => <Map<String, dynamic>>[]);

    if (!mounted) return;
    setState(() {
      _events = events;
      _employees = employees;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final glassAppBar = const GlassAppBar(title: Text('Ma communauté'));
    final topPadding =
        glassAppBar.preferredSize.height + MediaQuery.of(context).padding.top;

    return Scaffold(
      backgroundColor: colors.surface,
      body: Stack(
        children: [
          SafeArea(
            top: false,
            bottom: false,
            child: _isLoading
                ? Padding(
                    padding: EdgeInsets.only(top: topPadding),
                    child: const AppLoader(label: 'Chargement de vos événements...'),
                  )
                : _buildBody(colors, topPadding),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SizedBox(height: topPadding, child: glassAppBar),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(ColorScheme colors, double topPadding) {
    return ListView(
      padding: EdgeInsets.fromLTRB(16, topPadding + 12, 16, 32),
      children: [
        Text(
          'Événements',
          style: TextStyle(
              fontFamily: KartType.titles, fontSize: KartType.sectionTitle, fontWeight: FontWeight.w600, color: colors.onSurface),
        ),
        const SizedBox(height: 10),
        if (_events.isEmpty)
          Text('Aucun événement créé pour le moment.',
              style: TextStyle(color: colors.onSurface.withValues(alpha: 0.5)))
        else
          ..._events.map((event) => _EventRow(
                event: event,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CompanyEventParticipantsPage(
                      eventId: event.id,
                      eventName: event.name,
                      publicUrl: event.publicUrl,
                      imageUrl: event.imageUrl,
                      eventHasEnded: event.hasEnded,
                      canManageParticipants: context
                              .read<AuthProvider>()
                              .user
                              ?.isCompanyOwnerOrAdmin ==
                          true,
                      showInvitations: context
                              .read<AuthProvider>()
                              .user
                              ?.canManageCompanyEvents ==
                          true,
                    ),
                  ),
                ),
              )),
        if (_employees.isNotEmpty) ...[
          const SizedBox(height: 28),
          Text(
            'Employés',
            style: TextStyle(
                fontFamily: KartType.titles, fontSize: KartType.sectionTitle, fontWeight: FontWeight.w600, color: colors.onSurface),
          ),
          const SizedBox(height: 10),
          ..._employees.map((e) => _EmployeeRow(employee: e)),
        ],
      ],
    );
  }
}

class _EventRow extends StatelessWidget {
  final CompanyEventSummary event;
  final VoidCallback onTap;

  const _EventRow({required this.event, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colors.onSurface.withValues(alpha: 0.06)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.name,
                      style: TextStyle(
                          fontFamily: KartType.titles,
                          fontSize: KartType.cardTitle,
                          fontWeight: FontWeight.w600,
                          color: colors.onSurface),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${event.participantsCount} inscrit${event.participantsCount > 1 ? 's' : ''}'
                      '${event.hasEnded ? ' · Terminé' : ''}',
                      style: TextStyle(
                          fontSize: KartType.label, color: colors.onSurface.withValues(alpha: 0.55)),
                    ),
                    if (event.invitationsCount > 0) ...[
                      const SizedBox(height: 4),
                      _InvitationsCount(
                        confirmed: event.invitationsConfirmedCount,
                        invited: event.invitationsCount,
                      ),
                    ],
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded,
                  color: colors.onSurface.withValues(alpha: 0.3)),
            ],
          ),
        ),
      ),
    );
  }
}

/// « X confirmés / Y invités » (seulement si l'événement a des invitations).
class _InvitationsCount extends StatelessWidget {
  final int confirmed;
  final int invited;

  const _InvitationsCount({required this.confirmed, required this.invited});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final green = isDark ? const Color(0xFF34D399) : const Color(0xFF047857);
    return Row(
      children: [
        Icon(Icons.mark_email_read_outlined, size: 14, color: green),
        const SizedBox(width: 4),
        Text(
          '$confirmed confirmé${confirmed > 1 ? 's' : ''} / $invited invité${invited > 1 ? 's' : ''}',
          style: TextStyle(fontSize: KartType.label, fontWeight: FontWeight.w600, color: green),
        ),
      ],
    );
  }
}

class _EmployeeRow extends StatelessWidget {
  final Map<String, dynamic> employee;

  const _EmployeeRow({required this.employee});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final name =
        '${employee['firstname'] ?? ''} ${employee['lastname'] ?? ''}'.trim();
    final role = employee['company_role'] as String?;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: _themeBlue.withValues(alpha: 0.12),
            child: Text(
              name.isNotEmpty ? name[0].toUpperCase() : '?',
              style: const TextStyle( fontWeight: FontWeight.w600, color: _themeBlue),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              name.isEmpty ? (employee['email'] ?? '') : name,
              style: TextStyle(
                  fontFamily: KartType.titles,
                  fontSize: KartType.cardTitle, fontWeight: FontWeight.w600, color: colors.onSurface),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (role != null)
            Text(
              role == 'owner' ? 'Propriétaire' : role == 'admin' ? 'Admin' : role,
              style: TextStyle(fontSize: KartType.label, color: colors.onSurface.withValues(alpha: 0.5)),
            ),
        ],
      ),
    );
  }
}
