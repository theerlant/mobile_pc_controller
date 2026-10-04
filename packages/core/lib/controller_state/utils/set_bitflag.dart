/// Set bit flags from [source] at bit [index] to [state].
///
/// return a tuple containing [updatedFlag] and [changed].
/// Can be used to determine whether to notify external resource.
(int updatedFlag, bool changed) setBitFlag(int source, int index, bool state) {
  // 1. Check if the target bit is currently ON (true) or OFF (false)
  bool currentState = (source & (1 << index)) != 0;

  // 2. If the current state matches the desired state, no change is needed
  if (currentState == state) {
    return (source, false);
  }

  // 3. Otherwise, apply the bitwise change and return changed: true
  int updatedFlag;
  if (state) {
    updatedFlag = source | (1 << index);
  } else {
    updatedFlag = source & ~(1 << index);
  }

  return (updatedFlag, true);
}
