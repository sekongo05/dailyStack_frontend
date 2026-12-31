import '../../../core/network/api_response.dart';
import '../../../core/network/dio_client.dart';
import '../models/lesson_models.dart';

class ExamService {
  final DioClient _client;

  ExamService(this._client);

  Future<ChapterExamStatusDetail> getChapterExamStatus(int level) async {
    final res = await _client.dio.get('/exams/chapters/$level/status');
    final apiRes = ApiResponse<ChapterExamStatusDetail>.fromJson(
      res.data as Map<String, dynamic>,
      (d) => ChapterExamStatusDetail.fromJson(d as Map<String, dynamic>),
    );
    if (!apiRes.success || apiRes.data == null) {
      throw ApiException(
        apiRes.message ?? 'Impossible de charger le statut de l’examen.',
      );
    }
    return apiRes.data!;
  }

  Future<ChapterExamStartData> startChapterExam(int level) async {
    final res = await _client.dio.post('/exams/chapters/$level/start');
    final apiRes = ApiResponse<ChapterExamStartData>.fromJson(
      res.data as Map<String, dynamic>,
      (d) => ChapterExamStartData.fromJson(d as Map<String, dynamic>),
    );
    if (!apiRes.success || apiRes.data == null) {
      throw ApiException(
        apiRes.message ?? 'Impossible de démarrer l’examen.',
      );
    }
    return apiRes.data!;
  }

  Future<ChapterExamSubmitResult> submitChapterExam({
    required int level,
    required int attemptId,
    required List<Map<String, dynamic>> answers,
  }) async {
    final res = await _client.dio.post(
      '/exams/chapters/$level/submit',
      data: {
        'attemptId': attemptId,
        'answers': answers,
      },
    );
    final apiRes = ApiResponse<ChapterExamSubmitResult>.fromJson(
      res.data as Map<String, dynamic>,
      (d) => ChapterExamSubmitResult.fromJson(d as Map<String, dynamic>),
    );
    if (!apiRes.success || apiRes.data == null) {
      throw ApiException(
        apiRes.message ?? 'Impossible de soumettre l’examen.',
      );
    }
    return apiRes.data!;
  }

  Future<PlacementTestStatusDetail> getSpringBootPlacementStatus() async {
    final res = await _client.dio.get('/exams/spring-boot-placement/status');
    final apiRes = ApiResponse<PlacementTestStatusDetail>.fromJson(
      res.data as Map<String, dynamic>,
      (d) => PlacementTestStatusDetail.fromJson(d as Map<String, dynamic>),
    );
    if (!apiRes.success || apiRes.data == null) {
      throw ApiException(
        apiRes.message ?? 'Impossible de charger le statut du test global.',
      );
    }
    return apiRes.data!;
  }

  Future<PlacementTestStartData> startSpringBootPlacement() async {
    final res = await _client.dio.post('/exams/spring-boot-placement/start');
    final apiRes = ApiResponse<PlacementTestStartData>.fromJson(
      res.data as Map<String, dynamic>,
      (d) => PlacementTestStartData.fromJson(d as Map<String, dynamic>),
    );
    if (!apiRes.success || apiRes.data == null) {
      throw ApiException(
        apiRes.message ?? 'Impossible de démarrer le test global.',
      );
    }
    return apiRes.data!;
  }

  Future<PlacementTestSubmitResult> submitSpringBootPlacement({
    required int attemptId,
    required List<Map<String, dynamic>> answers,
  }) async {
    final res = await _client.dio.post(
      '/exams/spring-boot-placement/submit',
      data: {
        'attemptId': attemptId,
        'answers': answers,
      },
    );
    final apiRes = ApiResponse<PlacementTestSubmitResult>.fromJson(
      res.data as Map<String, dynamic>,
      (d) => PlacementTestSubmitResult.fromJson(d as Map<String, dynamic>),
    );
    if (!apiRes.success || apiRes.data == null) {
      throw ApiException(
        apiRes.message ?? 'Impossible de soumettre le test global.',
      );
    }
    return apiRes.data!;
  }
}
