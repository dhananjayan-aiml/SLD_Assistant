class ActivitySuggestion {
  final String title;
  final String description;
  final String icon;

  ActivitySuggestion({required this.title, required this.description, required this.icon});
}

class ActivityService {
  static List<ActivitySuggestion> getActivitiesForCluster(String cluster) {
    switch (cluster) {
      case 'Literacy Cluster':
        return [
          ActivitySuggestion(
            title: 'Phonemic Scavenger Hunt',
            description: 'Find 5 objects around the house that start with the "Sh" sound.',
            icon: '🔍',
          ),
          ActivitySuggestion(
            title: 'Rhyme Time',
            description: 'Read a poem together and have the child identify all rhyming word pairs.',
            icon: '🎵',
          ),
          ActivitySuggestion(
            title: 'Word Segments',
            description: 'Clap out the syllables for every item on the dinner table.',
            icon: '👏',
          ),
        ];
      case 'Visual & Motor Cluster':
        return [
          ActivitySuggestion(
            title: 'Mirror Letter Tracing',
            description: 'Use shaving cream or sand to trace large "b" and "d" letters to build muscle memory.',
            icon: '✋',
          ),
          ActivitySuggestion(
            title: 'I-Spy Grid',
            description: 'Use a newspaper page and have the child circle all instances of the letter "p" in 30 seconds.',
            icon: '👁️',
          ),
          ActivitySuggestion(
            title: 'Dot-to-Dot Mastery',
            description: 'Complex dot-to-dot puzzles to improve visual tracking and motor control.',
            icon: '🎨',
          ),
        ];
      case 'Executive Cluster':
        return [
          ActivitySuggestion(
            title: 'Simon Says (Reverse)',
            description: 'Perform the opposite of what Simon says to practice inhibitory control.',
            icon: '🔄',
          ),
          ActivitySuggestion(
            title: 'Grocery Memory',
            description: 'Tell the child 3 items to find in the fridge. Increase to 5 items to expand working memory.',
            icon: '🛒',
          ),
          ActivitySuggestion(
            title: 'Sequence Sort',
            description: 'Have the child put 4-5 pictures of a daily routine (e.g., brushing teeth) in the correct order.',
            icon: '📅',
          ),
        ];
      default:
        return [
          ActivitySuggestion(
            title: 'Shared Reading',
            description: 'Read for 15 minutes daily to foster a love for stories and vocabulary.',
            icon: '📖',
          ),
        ];
    }
  }
}
