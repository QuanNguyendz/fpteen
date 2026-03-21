void main() {
  bool isOpenNowTest(String? openingTime, String? closingTime) {
    if (openingTime == null || closingTime == null) return true;
    try {
      final now = DateTime.now();
      
      final cleanOpen = openingTime.split('+')[0].split('.')[0].trim();
      final cleanClose = closingTime.split('+')[0].split('.')[0].trim();

      print('cleanOpen: $cleanOpen, cleanClose: $cleanClose');

      final openParts = cleanOpen.split(':');
      final closeParts = cleanClose.split(':');
      if (openParts.length < 2 || closeParts.length < 2) return true;
      
      final oHour = int.parse(openParts[0]);
      final oMin = int.parse(openParts[1]);
      final cHour = int.parse(closeParts[0]);
      final cMin = int.parse(closeParts[1]);
      
      final currentMinutes = now.hour * 60 + now.minute;
      final openMinutes = oHour * 60 + oMin;
      final closeMinutes = cHour * 60 + cMin;
      
      print('Current: $currentMinutes, Open: $openMinutes, Close: $closeMinutes');
      
      if (closeMinutes >= openMinutes) {
        return currentMinutes >= openMinutes && currentMinutes <= closeMinutes;
      } else {
        return currentMinutes >= openMinutes || currentMinutes <= closeMinutes;
      }
    } catch (e) {
      print('Parse Error: $e');
      return false; 
    }
  }

  print('10:00:00 to 23:00:00 -> ${isOpenNowTest("10:00:00", "23:00:00")}');
  print('10:00 to 23:00 -> ${isOpenNowTest("10:00", "23:00")}');
  print('10:00:00+00 to 23:00:00+00 -> ${isOpenNowTest("10:00:00+00", "23:00:00+00")}');
}
