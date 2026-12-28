import '../../../../core/constants/api_config.dart';
import '../../../../data/database/database_helper.dart';
import '../../domain/entities/event.dart';
import '../../domain/repositories/event_repository.dart';
import '../datasources/event_remote_data_source.dart';
import '../models/event_model.dart';

class EventRepositoryImpl implements EventRepository {
  const EventRepositoryImpl(this.remote);

  factory EventRepositoryImpl.forSession() => EventRepositoryImpl(
    EventRemoteDataSource(
      baseUrl: Uri.parse(apiBaseUrl),
      accessToken: () async {
        final session = await DatabaseHelper.instance.getSession();
        return session?['token']?.toString();
      },
    ),
  );

  final EventRemoteDataSource remote;

  @override
  Future<List<Event>> getGroupEvents(String groupId) async {
    final models = await remote.getGroupEvents(groupId);
    return models.map(_toEntity).toList();
  }

  @override
  Future<Event> getEventById(String id) async {
    return _toEntity(await remote.getEventById(id));
  }

  @override
  Future<Event> createEvent(Event event) async {
    return _toEntity(await remote.createEvent(event));
  }

  @override
  Future<Event> updateEvent(Event event) async {
    return _toEntity(await remote.updateEvent(event));
  }

  Event _toEntity(EventModel model) {
    return Event(
      id: model.id,
      groupId: model.groupId,
      title: model.title,
      description: model.description,
      schedule: model.schedule,
      endsAt: model.endsAt,
      windowOpen: model.windowOpen,
      windowClose: model.windowClose,
      latitude: model.latitude,
      longitude: model.longitude,
      address: model.address,
      radiusMeters: model.radiusMeters,
      status: model.status,
      creatorId: model.creatorId,
      createdAt: model.createdAt,
      updatedAt: model.updatedAt,
    );
  }
}
