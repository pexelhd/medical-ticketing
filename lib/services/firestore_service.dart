import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/ticket_model.dart';
import '../models/appointment_model.dart';
import '../models/consultation_model.dart';
import '../models/notification_model.dart';
import '../models/audit_log_model.dart';
import '../models/user_model.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  bool _useLocalMode = false;

  // In-memory fallback storage for tickets when Firestore permissions block access.
  static final Map<String, TicketModel> _localTickets = {};
  static final StreamController<List<TicketModel>> _ticketsController =
      StreamController<List<TicketModel>>.broadcast();

  void _enableLocalMode() {
    if (_useLocalMode) return;
    _useLocalMode = true;
    // seed controller with current local tickets
    _ticketsController.add(_localTickets.values.toList());
  }

  Future<({String userId, String userName, String userRole})?>
      _getCurrentAuditUser() async {
    final firebaseUser = FirebaseAuth.instance.currentUser;
    if (firebaseUser == null) return null;

    try {
      final doc = await _usersCollection.doc(firebaseUser.uid).get();
      if (!doc.exists) {
        return (
          userId: firebaseUser.uid,
          userName: firebaseUser.email ?? 'User',
          userRole: 'unknown'
        );
      }

      final user = UserModel.fromFirestore(doc);
      return (userId: user.id, userName: user.fullName, userRole: user.role);
    } catch (_) {
      return (
        userId: firebaseUser.uid,
        userName: firebaseUser.email ?? 'User',
        userRole: 'unknown'
      );
    }
  }

  Future<void> _safeCreateAuditLog({
    required AuditAction action,
    required String description,
    String? targetId,
    String? targetType,
    Map<String, dynamic>? details,
  }) async {
    try {
      final auditUser = await _getCurrentAuditUser();
      if (auditUser == null) return;

      await createAuditLog(
        userId: auditUser.userId,
        userName: auditUser.userName,
        userRole: auditUser.userRole,
        action: action,
        description: description,
        targetId: targetId,
        targetType: targetType,
        details: details,
      );
    } catch (_) {
      // ignore audit log failures
    }
  }

  // ==================== TICKETS ====================

  CollectionReference get _ticketsCollection =>
      _firestore.collection('tickets');

  // Get today's tickets
  Stream<List<TicketModel>> getTodayTickets() {
    if (_useLocalMode) {
      return _ticketsController.stream.map((list) => list
          .where((t) {
            final today = DateTime.now();
            final startOfDay = DateTime(today.year, today.month, today.day);
            final endOfDay = startOfDay.add(const Duration(days: 1));
            return t.createdAt.isAfter(startOfDay) &&
                t.createdAt.isBefore(endOfDay);
          })
          .toList());
    }

    final today = DateTime.now();
    final startOfDay = DateTime(today.year, today.month, today.day);
    final endOfDay = startOfDay.add(const Duration(days: 1));

    return _ticketsCollection
        .where('createdAt',
            isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
        .where('createdAt', isLessThan: Timestamp.fromDate(endOfDay))
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => TicketModel.fromFirestore(doc))
            .toList());
  }

  // Get tickets by status
  Stream<List<TicketModel>> getTicketsByStatus(TicketStatus status) {
    if (_useLocalMode) {
      return _ticketsController.stream.map((list) => list
        .where((t) => t.status == status)
        .toList());
    }

    final today = DateTime.now();
    final startOfDay = DateTime(today.year, today.month, today.day);

    return _ticketsCollection
      .where('status', isEqualTo: status.name)
      .snapshots()
      .map((snapshot) {
        final list = snapshot.docs
            .map((doc) => TicketModel.fromFirestore(doc))
            .where((t) => t.createdAt.isAfter(startOfDay))
            .toList();
        list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
        return list;
      });
  }

  // Get patient's tickets
  Stream<List<TicketModel>> getPatientTickets(String patientId) {
    if (_useLocalMode) {
      return _ticketsController.stream
        .map((list) => list
          .where((t) => t.patientId == patientId)
          .toList()
          .reversed
          .toList())
        .map((l) => l.take(20).toList());
    }

    return _ticketsCollection
      .where('patientId', isEqualTo: patientId)
      .snapshots()
      .map((snapshot) {
        final list = snapshot.docs
            .map((doc) => TicketModel.fromFirestore(doc))
            .toList();
        list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return list;
      });
  }

  Stream<Map<String, dynamic>?> getLatestTicketDataForPatient(
      String patientId) {
    return _ticketsCollection
        .where('patientId', isEqualTo: patientId)
        .snapshots()
        .map((snapshot) {
      if (snapshot.docs.isEmpty) return null;
      final sorted = snapshot.docs.toList()
        ..sort((a, b) {
          final aTs =
              ((a.data() as Map)['createdAt'] as Timestamp?)?.toDate();
          final bTs =
              ((b.data() as Map)['createdAt'] as Timestamp?)?.toDate();
          if (aTs == null) return 1;
          if (bTs == null) return -1;
          return bTs.compareTo(aTs);
        });
      return sorted.first.data() as Map<String, dynamic>;
    });
  }

  // Get patient's active ticket for today
  Future<TicketModel?> getPatientActiveTicket(String patientId) async {
    final today = DateTime.now();
    final startOfDay = DateTime(today.year, today.month, today.day);
    if (_useLocalMode) {
      final list = _localTickets.values.where((t) {
        return t.patientId == patientId &&
            t.createdAt.isAfter(startOfDay) &&
            (t.status == TicketStatus.waiting ||
                t.status == TicketStatus.called ||
                t.status == TicketStatus.inProgress);
      }).toList();
      if (list.isEmpty) return null;
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list.first;
    }

    final snapshot = await _ticketsCollection
        .where('patientId', isEqualTo: patientId)
        .where('createdAt',
            isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
        .where('status', whereIn: ['waiting', 'called', 'inProgress'])
        .limit(1)
        .get();

    if (snapshot.docs.isEmpty) return null;
    return TicketModel.fromFirestore(snapshot.docs.first);
  }

  // Create ticket
  Future<TicketModel> createTicket({
    required String patientId,
    required String patientName,
    String? department,
    String? chiefComplaint,
    TicketPriority priority = TicketPriority.normal,
  }) async {
    try {
      // Get next queue number for today
      final queueNumber = await _getNextQueueNumber();

      final docRef = _ticketsCollection.doc();

      // Prepare the payload and use server timestamp for createdAt so ordering
      // and history are consistent across clients.
      final payload = {
        'patientId': patientId,
        'patientName': patientName,
        'queueNumber': queueNumber,
        'status': TicketStatus.waiting.name,
        'priority': priority.name,
        'department': department,
        'chiefComplaint': chiefComplaint,
        'createdAt': FieldValue.serverTimestamp(),
      };

      await docRef.set(payload);

      // Read back the saved document so we return a TicketModel with the
      // server-assigned timestamp and canonical data.
      final saved = await docRef.get();
      final ticket = TicketModel.fromFirestore(saved);

      await _safeCreateAuditLog(
        action: AuditAction.ticketCreated,
        description: 'Ticket #${ticket.queueNumber} created for $patientName',
        targetId: ticket.id,
        targetType: 'ticket',
        details: {
          'patientId': patientId,
          'patientName': patientName,
          'queueNumber': ticket.queueNumber,
          'department': department,
        },
      );

      return ticket;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        // switch to local fallback mode and create ticket locally
        _enableLocalMode();
        final queueNumber = await _getNextQueueNumber();
        final id = DateTime.now().microsecondsSinceEpoch.toString();
        final ticket = TicketModel(
          id: id,
          patientId: patientId,
          patientName: patientName,
          queueNumber: queueNumber,
          status: TicketStatus.waiting,
          priority: priority,
          department: department,
          chiefComplaint: chiefComplaint,
          createdAt: DateTime.now(),
        );
        _localTickets[id] = ticket;
        _ticketsController.add(_localTickets.values.toList());
        return ticket;
      }
      rethrow;
    }
  }

  Future<int> _getNextQueueNumber() async {
    if (_useLocalMode) {
      final today = DateTime.now();
      final startOfDay = DateTime(today.year, today.month, today.day);
      final list = _localTickets.values
        .where((t) => t.createdAt.isAfter(startOfDay))
        .toList();
      if (list.isEmpty) return 1;
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list.first.queueNumber + 1;
    }

    final today = DateTime.now();
    final startOfDay = DateTime(today.year, today.month, today.day);

    final snapshot = await _ticketsCollection
      .where('createdAt',
        isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
      .orderBy('createdAt', descending: true)
      .limit(1)
      .get();

    if (snapshot.docs.isEmpty) return 1;
    final lastTicket = TicketModel.fromFirestore(snapshot.docs.first);
    return lastTicket.queueNumber + 1;
  }

  // Update ticket
  Future<void> updateTicket(String ticketId, Map<String, dynamic> data) async {
    try {
      await _ticketsCollection.doc(ticketId).update(data);
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        _enableLocalMode();
        final existing = _localTickets[ticketId];
        if (existing != null) {
          final updated = existing.copyWith(
            assignedDoctorId: data['assignedDoctorId'] ?? existing.assignedDoctorId,
            assignedDoctorName: data['assignedDoctorName'] ?? existing.assignedDoctorName,
            status: data['status'] != null
                ? TicketStatus.values.firstWhere((s) => s.name == data['status'], orElse: () => existing.status)
                : existing.status,
            calledAt: data['calledAt'] != null ? DateTime.now() : existing.calledAt,
            completedAt: data['completedAt'] != null ? DateTime.now() : existing.completedAt,
          );
          _localTickets[ticketId] = updated;
          _ticketsController.add(_localTickets.values.toList());
        }
      } else {
        rethrow;
      }
    }
  }

  // Call patient (update status to called)
  Future<void> callPatient(String ticketId,
      {String? assignedDoctorId, String? assignedDoctorName}) async {
    final data = {
      'status': TicketStatus.called.name,
      'calledAt': Timestamp.now(),
    };
    if (assignedDoctorId != null) {
      data['assignedDoctorId'] = assignedDoctorId;
    }
    if (assignedDoctorName != null) {
      data['assignedDoctorName'] = assignedDoctorName;
    }
    try {
      await _ticketsCollection.doc(ticketId).update(data);
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        _enableLocalMode();
        final existing = _localTickets[ticketId];
        if (existing != null) {
          final updated = existing.copyWith(
            status: TicketStatus.called,
            assignedDoctorId: assignedDoctorId ?? existing.assignedDoctorId,
            assignedDoctorName: assignedDoctorName ?? existing.assignedDoctorName,
            calledAt: DateTime.now(),
          );
          _localTickets[ticketId] = updated;
          _ticketsController.add(_localTickets.values.toList());
        }
      } else {
        rethrow;
      }
    }
  }

  // Start consultation (update status to inProgress)
  Future<void> startConsultation(
      String ticketId, String doctorId, String doctorName) async {
    try {
      await _ticketsCollection.doc(ticketId).update({
        'status': TicketStatus.inProgress.name,
        'assignedDoctorId': doctorId,
        'assignedDoctorName': doctorName,
      });
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        _enableLocalMode();
        final existing = _localTickets[ticketId];
        if (existing != null) {
          final updated = existing.copyWith(
            status: TicketStatus.inProgress,
            assignedDoctorId: doctorId,
            assignedDoctorName: doctorName,
          );
          _localTickets[ticketId] = updated;
          _ticketsController.add(_localTickets.values.toList());
        }
      } else {
        rethrow;
      }
    }
  }

  // Complete ticket
  Future<void> completeTicket(String ticketId) async {
    try {
      await _ticketsCollection.doc(ticketId).update({
        'status': TicketStatus.completed.name,
        'completedAt': Timestamp.now(),
      });

      await _safeCreateAuditLog(
        action: AuditAction.ticketCompleted,
        description: 'Ticket completed',
        targetId: ticketId,
        targetType: 'ticket',
      );
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        _enableLocalMode();
        final existing = _localTickets[ticketId];
        if (existing != null) {
          final updated = existing.copyWith(
            status: TicketStatus.completed,
            completedAt: DateTime.now(),
          );
          _localTickets[ticketId] = updated;
          _ticketsController.add(_localTickets.values.toList());
        }
      } else {
        rethrow;
      }
    }
  }

  // Cancel ticket
  Future<void> cancelTicket(String ticketId) async {
    await _ticketsCollection.doc(ticketId).update({
      'status': TicketStatus.cancelled.name,
    });

    await _safeCreateAuditLog(
      action: AuditAction.ticketCancelled,
      description: 'Ticket cancelled',
      targetId: ticketId,
      targetType: 'ticket',
    );
  }

  // Get tickets assigned to a doctor
  Stream<List<TicketModel>> getDoctorTickets(String doctorId) {
    if (_useLocalMode) {
      return _ticketsController.stream.map((list) => list
        .where((t) => t.assignedDoctorId == doctorId)
        .toList());
    }

    final today = DateTime.now();
    final startOfDay = DateTime(today.year, today.month, today.day);

    return _ticketsCollection
      .where('assignedDoctorId', isEqualTo: doctorId)
      .snapshots()
      .map((snapshot) {
        final list = snapshot.docs
            .map((doc) => TicketModel.fromFirestore(doc))
            .where((t) => t.createdAt.isAfter(startOfDay))
            .toList();
        list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
        return list;
      });
  }

  // Get queue stats for today
  Future<Map<String, int>> getQueueStats() async {
    final today = DateTime.now();
    final startOfDay = DateTime(today.year, today.month, today.day);

    if (_useLocalMode) {
      final list = _localTickets.values
          .where((t) => t.createdAt.isAfter(startOfDay))
          .toList();
      int waiting = 0, inProgress = 0, completed = 0;
      for (var ticket in list) {
        switch (ticket.status) {
          case TicketStatus.waiting:
          case TicketStatus.called:
            waiting++;
            break;
          case TicketStatus.inProgress:
            inProgress++;
            break;
          case TicketStatus.completed:
            completed++;
            break;
          default:
            break;
        }
      }

      return {
        'total': list.length,
        'waiting': waiting,
        'inProgress': inProgress,
        'completed': completed,
      };
    }

    final snapshot = await _ticketsCollection
        .where('createdAt',
            isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
        .get();

    int waiting = 0, inProgress = 0, completed = 0;
    for (var doc in snapshot.docs) {
      final ticket = TicketModel.fromFirestore(doc);
      switch (ticket.status) {
        case TicketStatus.waiting:
        case TicketStatus.called:
          waiting++;
          break;
        case TicketStatus.inProgress:
          inProgress++;
          break;
        case TicketStatus.completed:
          completed++;
          break;
        default:
          break;
      }
    }

    return {
      'total': snapshot.docs.length,
      'waiting': waiting,
      'inProgress': inProgress,
      'completed': completed,
    };
  }

  // ==================== APPOINTMENTS ====================

  CollectionReference get _appointmentsCollection =>
      _firestore.collection('appointments');

  // Get patient's appointments — sorted client-side to avoid requiring a
  // composite Firestore index on (patientId, appointmentDate).
  Stream<List<AppointmentModel>> getPatientAppointments(String patientId) {
    return _appointmentsCollection
        .where('patientId', isEqualTo: patientId)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .map((doc) => AppointmentModel.fromFirestore(doc))
          .toList();
      list.sort((a, b) => b.appointmentDate.compareTo(a.appointmentDate));
      return list;
    });
  }

  // Get doctor's appointments — sorted client-side for the same reason.
  Stream<List<AppointmentModel>> getDoctorAppointments(String doctorId) {
    return _appointmentsCollection
        .where('doctorId', isEqualTo: doctorId)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .map((doc) => AppointmentModel.fromFirestore(doc))
          .toList();
      list.sort((a, b) => a.appointmentDate.compareTo(b.appointmentDate));
      return list;
    });
  }

  // Get appointments for a specific date
  Stream<List<AppointmentModel>> getAppointmentsByDate(DateTime date) {
    final startOfDay = DateTime(date.year, date.month, date.day);
    final endOfDay = startOfDay.add(const Duration(days: 1));

    return _appointmentsCollection
        .where('appointmentDate',
            isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
        .where('appointmentDate', isLessThan: Timestamp.fromDate(endOfDay))
        .orderBy('appointmentDate')
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => AppointmentModel.fromFirestore(doc))
            .toList());
  }

  // Create appointment
  Future<AppointmentModel> createAppointment({
    required String patientId,
    required String patientName,
    required String doctorId,
    required String doctorName,
    String? department,
    required DateTime appointmentDate,
    required String timeSlot,
    String? reason,
  }) async {
    final docRef = _appointmentsCollection.doc();
    final appointment = AppointmentModel(
      id: docRef.id,
      patientId: patientId,
      patientName: patientName,
      doctorId: doctorId,
      doctorName: doctorName,
      department: department,
      appointmentDate: appointmentDate,
      timeSlot: timeSlot,
      status: AppointmentStatus.scheduled,
      reason: reason,
      createdAt: DateTime.now(),
    );

    await docRef.set(appointment.toFirestore());

    await _safeCreateAuditLog(
      action: AuditAction.appointmentCreated,
      description: 'Appointment booked for $patientName',
      targetId: appointment.id,
      targetType: 'appointment',
      details: {
        'patientId': patientId,
        'patientName': patientName,
        'doctorId': doctorId,
        'doctorName': doctorName,
        'department': department,
        'appointmentDate': Timestamp.fromDate(appointmentDate),
        'timeSlot': timeSlot,
      },
    );

    return appointment;
  }

  // Update appointment
  Future<void> updateAppointment(
      String appointmentId, Map<String, dynamic> data) async {
    await _appointmentsCollection.doc(appointmentId).update(data);
  }

  // Cancel appointment
  Future<void> cancelAppointment(String appointmentId) async {
    await _appointmentsCollection.doc(appointmentId).update({
      'status': AppointmentStatus.cancelled.name,
    });

    await _safeCreateAuditLog(
      action: AuditAction.appointmentCancelled,
      description: 'Appointment cancelled',
      targetId: appointmentId,
      targetType: 'appointment',
    );
  }

  // ==================== CONSULTATIONS ====================

  CollectionReference get _consultationsCollection =>
      _firestore.collection('consultations');

  // Get patient's consultations (medical records)
  Stream<List<ConsultationModel>> getPatientConsultations(String patientId) {
    return _consultationsCollection
        .where('patientId', isEqualTo: patientId)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .map((doc) => ConsultationModel.fromFirestore(doc))
          .toList();
      list.sort(
          (a, b) => b.consultationDate.compareTo(a.consultationDate));
      return list;
    });
  }

  // Get doctor's consultations
  Stream<List<ConsultationModel>> getDoctorConsultations(String doctorId) {
    return _consultationsCollection
        .where('doctorId', isEqualTo: doctorId)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .map((doc) => ConsultationModel.fromFirestore(doc))
          .toList();
      list.sort(
          (a, b) => b.consultationDate.compareTo(a.consultationDate));
      return list;
    });
  }

  // Create consultation
  Future<ConsultationModel> createConsultation({
    required String ticketId,
    required String patientId,
    required String patientName,
    required String doctorId,
    required String doctorName,
    String? department,
    String? chiefComplaint,
    String? diagnosis,
    String? treatment,
    List<String>? prescriptions,
    List<String>? labOrders,
    String? notes,
    String? followUpDate,
    String? vitalSigns,
  }) async {
    final docRef = _consultationsCollection.doc();
    final consultation = ConsultationModel(
      id: docRef.id,
      ticketId: ticketId,
      patientId: patientId,
      patientName: patientName,
      doctorId: doctorId,
      doctorName: doctorName,
      department: department,
      chiefComplaint: chiefComplaint,
      diagnosis: diagnosis,
      treatment: treatment,
      prescriptions: prescriptions,
      labOrders: labOrders,
      notes: notes,
      followUpDate: followUpDate,
      vitalSigns: vitalSigns,
      consultationDate: DateTime.now(),
      createdAt: DateTime.now(),
    );

    await docRef.set(consultation.toFirestore());
    return consultation;
  }

  // Update consultation
  Future<void> updateConsultation(
      String consultationId, Map<String, dynamic> data) async {
    await _consultationsCollection.doc(consultationId).update(data);
  }

  // ==================== NOTIFICATIONS ====================

  CollectionReference get _notificationsCollection =>
      _firestore.collection('notifications');

  // Get user's notifications
  Stream<List<NotificationModel>> getUserNotifications(String userId) {
    return _notificationsCollection
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .map((doc) => NotificationModel.fromFirestore(doc))
          .toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list.take(50).toList();
    });
  }

  // Get unread notifications count
  Stream<int> getUnreadNotificationsCount(String userId) {
    return _notificationsCollection
        .where('userId', isEqualTo: userId)
        .where('isRead', isEqualTo: false)
        .snapshots()
        .map((snapshot) => snapshot.docs.length);
  }

  // Create notification
  Future<void> createNotification({
    required String userId,
    required String title,
    required String message,
    required NotificationType type,
    String? relatedId,
  }) async {
    final docRef = _notificationsCollection.doc();
    final notification = NotificationModel(
      id: docRef.id,
      userId: userId,
      title: title,
      message: message,
      type: type,
      createdAt: DateTime.now(),
      relatedId: relatedId,
    );

    await docRef.set(notification.toFirestore());
  }

  // Mark notification as read
  Future<void> markNotificationAsRead(String notificationId) async {
    await _notificationsCollection.doc(notificationId).update({'isRead': true});
  }

  // Mark all notifications as read
  Future<void> markAllNotificationsAsRead(String userId) async {
    final snapshot = await _notificationsCollection
        .where('userId', isEqualTo: userId)
        .where('isRead', isEqualTo: false)
        .get();

    final batch = _firestore.batch();
    for (var doc in snapshot.docs) {
      batch.update(doc.reference, {'isRead': true});
    }
    await batch.commit();
  }

  // ==================== REFILL REQUESTS ====================
  // NEW: prescription refill requests, tied to a specific consultation.
  // Status starts as 'pending' so staff can review/approve later from
  // their own screens (not yet built — this just lays the data down).

  CollectionReference get _refillRequestsCollection =>
      _firestore.collection('refill_requests');

  Future<void> createRefillRequest({
    required String patientId,
    required String patientName,
    required String consultationId,
    String? doctorId,
    required String doctorName,
    required List<String> medications,
  }) async {
    final docRef = _refillRequestsCollection.doc();
    await docRef.set({
      'patientId': patientId,
      'patientName': patientName,
      'consultationId': consultationId,
      'doctorId': doctorId,
      'doctorName': doctorName,
      'medications': medications,
      'status': 'pending',
      'createdAt': Timestamp.now(),
    });
  }

  // Get a patient's own refill requests (for future use, e.g. showing
  // request status on the Records screen)
  Stream<List<Map<String, dynamic>>> getPatientRefillRequests(
      String patientId) {
    return _refillRequestsCollection
        .where('patientId', isEqualTo: patientId)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .map((doc) =>
              {'id': doc.id, ...doc.data() as Map<String, dynamic>})
          .toList();
      list.sort((a, b) {
        final aTs = (a['createdAt'] as Timestamp?)?.toDate();
        final bTs = (b['createdAt'] as Timestamp?)?.toDate();
        if (aTs == null) return 1;
        if (bTs == null) return -1;
        return bTs.compareTo(aTs);
      });
      return list;
    });
  }

  // ==================== USERS ====================

  CollectionReference get _usersCollection => _firestore.collection('users');

  // Get all users
  Stream<List<UserModel>> getAllUsers() {
    return _usersCollection.snapshots().map((snapshot) {
      final users =
          snapshot.docs.map((doc) => UserModel.fromFirestore(doc)).toList();
      users.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return users;
    });
  }

  // Get users by role
  Stream<List<UserModel>> getUsersByRole(String role) {
    return _usersCollection.where('role', isEqualTo: role).snapshots().map(
      (snapshot) {
        final users =
            snapshot.docs.map((doc) => UserModel.fromFirestore(doc)).toList();
        users.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return users;
      },
    );
  }

  Stream<List<UserModel>> getActivePatients() {
    return _usersCollection
        .where('role', isEqualTo: 'patient')
        .where('isActive', isEqualTo: true)
        .snapshots()
        .map(
      (snapshot) {
        final users =
            snapshot.docs.map((doc) => UserModel.fromFirestore(doc)).toList();
        users.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return users;
      },
    );
  }

  // Get active doctors
  Stream<List<UserModel>> getActiveDoctors() {
    return _usersCollection
        .where('role', isEqualTo: 'doctor')
        .where('isActive', isEqualTo: true)
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => UserModel.fromFirestore(doc)).toList());
  }

  // Get user by ID
  Future<UserModel?> getUserById(String userId) async {
    final doc = await _usersCollection.doc(userId).get();
    if (!doc.exists) return null;
    return UserModel.fromFirestore(doc);
  }

  // Update user
  Future<void> updateUser(String userId, Map<String, dynamic> data) async {
    await _usersCollection.doc(userId).update(data);
  }

  // Delete user (soft delete - set isActive to false)
  Future<void> deleteUser(String userId) async {
    await _usersCollection.doc(userId).update({'isActive': false});
  }

  // Get user stats
  Future<Map<String, int>> getUserStats() async {
    final snapshot = await _usersCollection.get();

    int patients = 0, nurses = 0, doctors = 0, admins = 0;
    for (var doc in snapshot.docs) {
      final user = UserModel.fromFirestore(doc);
      switch (user.role) {
        case 'patient':
          patients++;
          break;
        case 'nurse':
          nurses++;
          break;
        case 'doctor':
          doctors++;
          break;
        case 'admin':
          admins++;
          break;
      }
    }

    return {
      'total': snapshot.docs.length,
      'patients': patients,
      'nurses': nurses,
      'doctors': doctors,
      'admins': admins,
    };
  }

  // ==================== AUDIT LOGS ====================

  CollectionReference get _auditLogsCollection =>
      _firestore.collection('audit_logs');

  // Get audit logs
  Stream<List<AuditLogModel>> getAuditLogs({int limit = 100}) {
    return _auditLogsCollection
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => AuditLogModel.fromFirestore(doc))
            .toList());
  }

  // Get audit logs by action
  Stream<List<AuditLogModel>> getAuditLogsByAction(AuditAction action) {
    return _auditLogsCollection
        .where('action', isEqualTo: action.name)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .map((doc) => AuditLogModel.fromFirestore(doc))
          .toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list.take(100).toList();
    });
  }

  // Create audit log
  Future<void> createAuditLog({
    required String userId,
    required String userName,
    required String userRole,
    required AuditAction action,
    required String description,
    String? targetId,
    String? targetType,
    Map<String, dynamic>? details,
  }) async {
    final docRef = _auditLogsCollection.doc();
    final auditLog = AuditLogModel(
      id: docRef.id,
      userId: userId,
      userName: userName,
      userRole: userRole,
      action: action,
      description: description,
      targetId: targetId,
      targetType: targetType,
      details: details,
      createdAt: DateTime.now(),
    );

    await docRef.set(auditLog.toFirestore());
  }

  // ==================== DASHBOARD STATS ====================

  Future<Map<String, dynamic>> getDashboardStats() async {
    final today = DateTime.now();
    final startOfDay = DateTime(today.year, today.month, today.day);
    final startOfMonth = DateTime(today.year, today.month, 1);

    final todayTicketsSnapshot = await _ticketsCollection
        .where('createdAt',
            isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
        .get();

    final todayAppointmentsSnapshot = await _appointmentsCollection
        .where('appointmentDate',
            isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
        .where('appointmentDate',
            isLessThan:
                Timestamp.fromDate(startOfDay.add(const Duration(days: 1))))
        .get();

    final monthlyConsultationsSnapshot = await _consultationsCollection
        .where('consultationDate',
            isGreaterThanOrEqualTo: Timestamp.fromDate(startOfMonth))
        .get();

    final userStats = await getUserStats();

    return {
      'todayTickets': todayTicketsSnapshot.docs.length,
      'todayAppointments': todayAppointmentsSnapshot.docs.length,
      'monthlyConsultations': monthlyConsultationsSnapshot.docs.length,
      ...userStats,
    };
  }

  // Admin dashboard stats
  Future<Map<String, int>> getAdminDashboardStats() async {
    final today = DateTime.now();
    final startOfDay = DateTime(today.year, today.month, today.day);

    final usersSnapshot = await _usersCollection.get();
    int totalUsers = usersSnapshot.docs.length;
    int totalDoctors = 0;
    int totalNurses = 0;
    int totalPatients = 0;

    for (var doc in usersSnapshot.docs) {
      final role = doc.data() as Map<String, dynamic>;
      switch (role['role']) {
        case 'doctor':
          totalDoctors++;
          break;
        case 'nurse':
          totalNurses++;
          break;
        case 'patient':
          totalPatients++;
          break;
      }
    }

    final todayTicketsSnapshot = await _ticketsCollection
        .where('createdAt',
            isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
        .get();

    final todayAppointmentsSnapshot = await _appointmentsCollection
        .where('appointmentDate',
            isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
        .where('appointmentDate',
            isLessThan:
                Timestamp.fromDate(startOfDay.add(const Duration(days: 1))))
        .get();

    return {
      'totalUsers': totalUsers,
      'totalDoctors': totalDoctors,
      'totalNurses': totalNurses,
      'totalPatients': totalPatients,
      'todayTickets': todayTicketsSnapshot.docs.length,
      'todayAppointments': todayAppointmentsSnapshot.docs.length,
    };
  }
}