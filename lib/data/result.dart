// Вердикт: данные или сообщение для экрана. Ожидаемый отказ — значение, а не исключение.
sealed class Result<T> {
  const Result();
}

class Ok<T> extends Result<T> {
  const Ok(this.value);
  final T value;
}

class Err<T> extends Result<T> {
  const Err(this.msg, {this.offline = false});
  final String msg;
  final bool offline; // сервер недоступен: можно взять кэш или отложить запись
}
