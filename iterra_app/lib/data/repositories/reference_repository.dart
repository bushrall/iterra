import '../mock/mock_reference.dart';
import '../reference/wilayas.dart';
import '../models/reference_data.dart';

/// Static reference data: categories, wilayas, meeting places.
class ReferenceRepository {
  const ReferenceRepository();

  List<Category> get categories => mockCategories;
  List<Wilaya> get wilayas => wilayas58;
  List<MeetingPlace> get meetingPlaces => mockMeetingPlaces;

  Category category(String id) => mockCategories.firstWhere((c) => c.id == id, orElse: () => mockCategories.last);
  Wilaya wilaya(String id) => wilayas58.firstWhere((w) => w.id == id, orElse: () => wilayas58.first);
}
