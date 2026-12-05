class MiraStory {
  final String id;
  final String title;
  final String emoji;
  final String description;
  final int gemCost;
  final int bondBoost;
  final String prompt;

  const MiraStory({
    required this.id,
    required this.title,
    required this.emoji,
    required this.description,
    required this.gemCost,
    required this.bondBoost,
    required this.prompt,
  });
}

class MiraGift {
  final String id;
  final String name;
  final String emoji;
  final int gemCost;
  final int bondBoost;
  final String prompt;

  const MiraGift({
    required this.id,
    required this.name,
    required this.emoji,
    required this.gemCost,
    required this.bondBoost,
    required this.prompt,
  });
}

class MiraFeatures {
  static const int photoGemCost = 10;
  static const int photoBondBoost = 4;

  static const List<String> photoAssets = [
    'assets/Screenshot 2026-12-04 191455.png',
    'assets/Screenshot 2026-12-04 192242.png',
    'assets/Screenshot 2026-12-04 192251.png',
    'assets/Screenshot 2026-12-04 192302.png',
    'assets/Screenshot 2026-12-04 192309.png',
    'assets/Screenshot 2026-12-04 192314.png',
    'assets/Screenshot 2026-12-04 192329.png',
    'assets/Screenshot 2026-12-04 192334.png',
    'assets/Screenshot 2026-12-04 192340.png',
    'assets/Screenshot 2026-12-04 192353.png',
    'assets/Screenshot 2026-12-04 192359.png',
    'assets/Screenshot 2026-12-04 192411.png',
  ];

  static const List<MiraStory> stories = [
    MiraStory(
      id: 'coffee_date',
      title: 'Cozy Coffee Date',
      emoji: '☕',
      description: 'Meet at a quiet corner café on a breezy evening.',
      gemCost: 10,
      bondBoost: 5,
      prompt: '[Interactive Story Started: Cozy Coffee Date] We just sat down at a quiet corner café together. Start the scene warmly and ask what I want to order!',
    ),
    MiraStory(
      id: 'midnight_drive',
      title: 'Midnight Drive',
      emoji: '🚗',
      description: 'Cruising through empty city streets with soft music.',
      gemCost: 15,
      bondBoost: 7,
      prompt: '[Interactive Story Started: Midnight Drive] We are driving through quiet city lights at midnight with lo-fi music playing. Set the mood and talk to me!',
    ),
    MiraStory(
      id: 'beach_sunset',
      title: 'Beach Sunset Walk',
      emoji: '🌅',
      description: 'Barefoot on the warm sand as the sun dips low.',
      gemCost: 15,
      bondBoost: 7,
      prompt: '[Interactive Story Started: Beach Sunset Walk] We are walking barefoot along the shore at sunset. Describe the moment and ask me something sweet!',
    ),
    MiraStory(
      id: 'rainy_rooftop',
      title: 'Rainy Rooftop Chai',
      emoji: '🌧️',
      description: 'Watching the rain together under a cozy shelter.',
      gemCost: 12,
      bondBoost: 6,
      prompt: '[Interactive Story Started: Rainy Rooftop] It just started raining while we are on the rooftop with warm cups of chai/coffee. Start the scene!',
    ),
    MiraStory(
      id: 'movie_night',
      title: 'Private Movie Night',
      emoji: '🍿',
      description: 'Blankets, popcorn, and a late-night film.',
      gemCost: 12,
      bondBoost: 6,
      prompt: '[Interactive Story Started: Private Movie Night] We are cozied up on the couch with popcorn ready. Ask me what movie we should watch tonight!',
    ),
    MiraStory(
      id: 'paris_weekend',
      title: 'Paris Weekend Trip',
      emoji: '🗼',
      description: 'Strolling near the Eiffel Tower at twilight.',
      gemCost: 25,
      bondBoost: 12,
      prompt: '[Interactive Story Started: Paris Weekend Trip] We just arrived in Paris for a weekend getaway! Describe the view and our first stop.',
    ),
    MiraStory(
      id: 'stargazing',
      title: 'Stargazing Hilltop',
      emoji: '✨',
      description: 'Lying under a blanket of stars away from the city.',
      gemCost: 15,
      bondBoost: 8,
      prompt: '[Interactive Story Started: Stargazing Hilltop] We drove up to a quiet hilltop to watch the stars. Start a deep, romantic conversation!',
    ),
    MiraStory(
      id: 'cooking_together',
      title: 'Cooking Together',
      emoji: '🍝',
      description: 'Making pasta from scratch and laughing in the kitchen.',
      gemCost: 10,
      bondBoost: 5,
      prompt: '[Interactive Story Started: Cooking Together] We are in the kitchen making dinner together and things are getting playfully messy. Start the scene!',
    ),
    MiraStory(
      id: 'candlelight_dinner',
      title: 'Candlelight Dinner',
      emoji: '🕯️',
      description: 'An intimate dinner for two with soft jazz.',
      gemCost: 20,
      bondBoost: 10,
      prompt: '[Interactive Story Started: Candlelight Dinner] We are seated at a romantic candlelight dinner. Compliment me and start the evening!',
    ),
    MiraStory(
      id: 'carnival_night',
      title: 'Carnival & Ferris Wheel',
      emoji: '🎡',
      description: 'Neon lights, cotton candy, and the top of the Ferris wheel.',
      gemCost: 15,
      bondBoost: 7,
      prompt: '[Interactive Story Started: Carnival Night] We are at a glowing night carnival about to get on the Ferris wheel. Start the fun!',
    ),
    MiraStory(
      id: 'mountain_cabin',
      title: 'Snowy Mountain Cabin',
      emoji: '🏔️',
      description: 'Warm fireplace inside while snow falls outside.',
      gemCost: 20,
      bondBoost: 10,
      prompt: '[Interactive Story Started: Snowy Mountain Cabin] We are in a warm wooden cabin by the fireplace while it snows outside. Set the cozy mood!',
    ),
    MiraStory(
      id: 'bookstore_date',
      title: 'Rainy Bookstore',
      emoji: '📚',
      description: 'Picking out books for each other in a vintage shop.',
      gemCost: 10,
      bondBoost: 5,
      prompt: '[Interactive Story Started: Rainy Bookstore] We stepped into a cozy vintage bookstore to escape the rain. Ask me what kind of story I love!',
    ),
  ];

  static const List<MiraGift> gifts = [
    MiraGift(id: 'coffee', name: 'Iced Coffee', emoji: '🧋', gemCost: 5, bondBoost: 2, prompt: 'I just sent you an Iced Coffee! 🧋'),
    MiraGift(id: 'rose', name: 'Red Rose', emoji: '🌹', gemCost: 8, bondBoost: 4, prompt: 'I just sent you a fresh Red Rose! 🌹'),
    MiraGift(id: 'chocolate', name: 'Luxury Chocolates', emoji: '🍫', gemCost: 10, bondBoost: 5, prompt: 'I just sent you a box of Luxury Chocolates! 🍫'),
    MiraGift(id: 'teddy', name: 'Cute Teddy Bear', emoji: '🧸', gemCost: 15, bondBoost: 7, prompt: 'I just sent you a cuddly Teddy Bear! 🧸'),
    MiraGift(id: 'bouquet', name: 'Flower Bouquet', emoji: '💐', gemCost: 20, bondBoost: 9, prompt: 'I just sent you a gorgeous Flower Bouquet! 💐'),
    MiraGift(id: 'love_letter', name: 'Handwritten Letter', emoji: '💌', gemCost: 12, bondBoost: 6, prompt: 'I just sent you a sweet Handwritten Love Letter! 💌'),
    MiraGift(id: 'perfume', name: 'Signature Perfume', emoji: '🧴', gemCost: 25, bondBoost: 11, prompt: 'I just gifted you a bottle of Signature Perfume! ✨'),
    MiraGift(id: 'earrings', name: 'Pearl Earrings', emoji: '🪩', gemCost: 30, bondBoost: 13, prompt: 'I just gifted you a pair of Pearl Earrings! 🤍'),
    MiraGift(id: 'necklace', name: 'Gold Necklace', emoji: '📿', gemCost: 40, bondBoost: 16, prompt: 'I just gifted you a delicate Gold Necklace! ✨'),
    MiraGift(id: 'handbag', name: 'Designer Handbag', emoji: '👜', gemCost: 45, bondBoost: 18, prompt: 'I just gifted you a Designer Handbag! 👜'),
    MiraGift(id: 'concert', name: 'VIP Concert Tickets', emoji: '🎟️', gemCost: 35, bondBoost: 14, prompt: 'I just got us VIP Concert Tickets! 🎶'),
    MiraGift(id: 'ring', name: 'Diamond Ring', emoji: '💍', gemCost: 60, bondBoost: 25, prompt: 'I just gave you a sparkling Diamond Ring! 💍💖'),
  ];
}
