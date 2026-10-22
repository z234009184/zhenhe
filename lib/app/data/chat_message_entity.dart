import 'dart:convert';
import 'package:zhenhe/app/data/user_profile_entity.dart';
import 'package:hive_ce/hive.dart';

enum ChatMessageType {
  text,
  image,
}

class ChatMessageEntity extends HiveObject {

  int? id;

  late String senderId;

  late String content;

  late int msgType; // 0: text, 1: image

  late DateTime createdAt;

  late String senderName;

  late String senderAvatar;

  late int senderGender;

  late int flag;

  ChatMessageEntity({
    this.id,
    required this.senderId,
    required this.content,
    required this.msgType,
    required this.createdAt,
    required this.senderName,
    required this.senderAvatar,
    required this.senderGender,
  });

  ChatMessageEntity.fromUser({
    int? id,
    required String content,
    required int msgType,
    required UserProfileEntity user,
  }) {
    this.id = id;
    senderId = user.id;
    this.content = content;
    this.msgType = msgType;
    createdAt = DateTime.now();
    senderName = user.username;
    senderAvatar = user.avatarUrl;
    senderGender = user.gender;
  }

  Map<String, dynamic> toJson() {
    return {
      'sender_id': senderId,
      'content': content,
      'msg_type': msgType,
      'created_at': createdAt.toIso8601String(),
      'sender_name': senderName,
      'sender_avatar': senderAvatar,
      'sender_gender': senderGender,
    };
  }

  factory ChatMessageEntity.fromJson(Map<String, dynamic> json) {
    return ChatMessageEntity(
      id: json['id'],
      senderId: json['sender_id'],
      content: json['content'],
      msgType: json['msg_type'],
      createdAt: DateTime.parse(json['created_at']),
      senderName: json['sender_name'],
      senderAvatar: json['sender_avatar'],
      senderGender: json['sender_gender'],
    );
  }

  @override
  String toString() {
    return jsonEncode(toJson());
  }
} 