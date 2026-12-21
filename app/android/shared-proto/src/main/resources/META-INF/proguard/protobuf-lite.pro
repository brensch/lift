# protobuf-javalite finds a message's fields by their names at runtime, so
# R8 must keep them (and their names), or messages between the phone and the
# watch fail with "Field workoutId_ for ... not found". The library's jar
# carries no rules of its own.
-keepclassmembers class * extends com.google.protobuf.GeneratedMessageLite {
    <fields>;
}
