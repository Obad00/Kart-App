import 'explore_user.dart';

enum RequestDirection { sent, received }

class ConnectionRequestItem {
  final int id;
  final RequestDirection direction;
  final String status; // pending | accepted | declined
  final DateTime? createdAt;
  // En contact par un scan, sans réponse du destinataire (absent d'un
  // serveur plus ancien : false).
  final bool closedByScan;
  final ExploreUser otherUser;

  ConnectionRequestItem({
    required this.id,
    required this.direction,
    required this.status,
    required this.otherUser,
    this.createdAt,
    this.closedByScan = false,
  });

  ConnectionRequestItem copyWith({required String status}) => ConnectionRequestItem(
        id: id,
        direction: direction,
        status: status,
        createdAt: createdAt,
        otherUser: otherUser,
      );

  factory ConnectionRequestItem.fromJson(Map<String, dynamic> json) {
    return ConnectionRequestItem(
      id: int.tryParse(json['id'].toString()) ?? 0,
      direction: json['direction'] == 'sent'
          ? RequestDirection.sent
          : RequestDirection.received,
      status: json['status'] ?? 'pending',
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
      closedByScan: json['closedByScan'] == true,
      otherUser:
          ExploreUser.fromJson(json['otherUser'] as Map<String, dynamic>),
    );
  }
}
