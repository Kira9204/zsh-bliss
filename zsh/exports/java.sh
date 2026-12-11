#!/usr/bin/env zsh
[[ -n "${JAVA_HOME:-}" ]] && return 0

_set_java_home() {
  local java_home= java_path java_settings
  local sdkman_dir="${SDKMAN_DIR:-$HOME/.sdkman}"

  if [[ -d "$sdkman_dir" ]]; then
    export SDKMAN_DIR="$sdkman_dir"
    if [[ -s "$sdkman_dir/bin/sdkman-init.sh" ]]; then
      source "$sdkman_dir/bin/sdkman-init.sh" || return $?
    fi
    java_home="${JAVA_HOME:-$sdkman_dir/candidates/java/current}"
  fi

  if [[ -z "$java_home" || ! -x "$java_home/bin/java" ]]; then
    unset JAVA_HOME
    java_path=$(builtin whence -p java) || return 0
    if ! java_settings=$("$java_path" -XshowSettings:properties -version 2>&1); then
      print -ru2 -- "java.sh: could not query $java_path: $java_settings"
      return 1
    fi
    java_home=$(print -r -- "$java_settings" | sed -n 's/^[[:space:]]*java\.home = //p') || return $?
    java_home="${java_home%$'\r'}"
    if [[ -z "$java_home" ]]; then
      print -ru2 -- "java.sh: $java_path did not report java.home"
      return 1
    fi
  fi

  case "$OSTYPE" in
    cygwin* | msys* | mingw*) java_home=$(cygpath -m "$java_home") || return $? ;;
  esac
  if [[ ! -x "$java_home/bin/java" ]]; then
    print -ru2 -- "java.sh: no java in $java_home/bin"
    return 1
  fi
  export JAVA_HOME="$java_home"
}

_set_java_home
unset -f _set_java_home

gradle-build() {
  local gradle_command=gradle
  [[ -f ./gradlew ]] && gradle_command=./gradlew
  "$gradle_command" --rerun-tasks clean build -x test
}
gradle-build-test() {
  local gradle_command=gradle
  [[ -f ./gradlew ]] && gradle_command=./gradlew
  "$gradle_command" --rerun-tasks clean build -x test
}
gradle-refresh() {
  local gradle_command=gradle
  [[ -f ./gradlew ]] && gradle_command=./gradlew
  "$gradle_command" --rerun-tasks clean build --refresh-dependencies -x test
}
gradle-refresh-test() {
  local gradle_command=gradle
  [[ -f ./gradlew ]] && gradle_command=./gradlew
  "$gradle_command" --rerun-tasks clean build --refresh-dependencies
}
gradle-run() {
  local gradle_command=gradle
  [[ -f ./gradlew ]] && gradle_command=./gradlew
  "$gradle_command" bootRun "$@"
}

maven-build() {
  local maven_command=mvn
  [[ -f ./mvnw ]] && maven_command=./mvnw
  "$maven_command" clean compile -DskipTests
}
maven-build-test() {
  local maven_command=mvn
  [[ -f ./mvnw ]] && maven_command=./mvnw
  "$maven_command" clean compile test
}
maven-refresh() {
  local maven_command=mvn
  [[ -f ./mvnw ]] && maven_command=./mvnw
  "$maven_command" -U clean compile -DskipTests
}
maven-refresh-test() {
  local maven_command=mvn
  [[ -f ./mvnw ]] && maven_command=./mvnw
  "$maven_command" -U clean compile test
}
maven-run() {
  local maven_command=mvn
  [[ -f ./mvnw ]] && maven_command=./mvnw
  "$maven_command" spring-boot:run "$@"
}
