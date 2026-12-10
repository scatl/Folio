typedef AdultContentMode = String;

const adultContentShow = 'show';
const adultContentBlur = 'blur';
const adultContentHide = 'hide';

const adultContentModes = <String>[adultContentShow, adultContentBlur, adultContentHide];

String normalizeAdultContent(String? raw) {
  final value = raw?.trim().toLowerCase() ?? '';
  if (adultContentModes.contains(value)) return value;
  return adultContentBlur;
}

bool isAdultFlag(bool? adult) => adult == true;

bool shouldBlurAdult(String mode, bool? adult) =>
    isAdultFlag(adult) && normalizeAdultContent(mode) == adultContentBlur;
