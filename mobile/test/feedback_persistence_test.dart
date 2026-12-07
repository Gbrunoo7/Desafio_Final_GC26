import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:itinerarios_personalizados/services/feedback_service.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('Votes survive a new instance, toggle and stay mutually exclusive',
      () async {
    final service = FeedbackService();
    await service.setVote('a', PlaceVote.liked);
    expect((await FeedbackService().loadFeedback()).liked, {'a'});
    await service.setVote('a', PlaceVote.rejected);
    final rejected = await FeedbackService().loadFeedback();
    expect(rejected.liked, isEmpty);
    expect(rejected.rejected, {'a'});
    await service.setVote('a', PlaceVote.none);
    expect((await service.loadFeedback()).rejected, isEmpty);
  });
  test('Concurrent votes do not overwrite one another', () async {
    await Future.wait([
      FeedbackService().setVote('a', PlaceVote.liked),
      FeedbackService().setVote('b', PlaceVote.rejected),
      FeedbackService().setVote('c', PlaceVote.liked),
    ]);
    final votes = await FeedbackService().loadFeedback();
    expect(votes.liked, {'a', 'c'});
    expect(votes.rejected, {'b'});
  });
  test('Legacy votes migrate and clearing does not resurrect them', () async {
    SharedPreferences.setMockInitialValues({
      'feedback_aprovados': ['a'],
      'feedback_rejeitados': ['b']
    });
    final service = FeedbackService();
    await service.setVote('c', PlaceVote.liked);
    expect((await service.loadFeedback()).liked, {'a', 'c'});
    await service.clearFeedback();
    expect((await FeedbackService().loadFeedback()).liked, isEmpty);
    expect((await FeedbackService().loadFeedback()).rejected, isEmpty);
  });
}
