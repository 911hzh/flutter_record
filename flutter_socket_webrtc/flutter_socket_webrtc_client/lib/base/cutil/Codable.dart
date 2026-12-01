/*
《代码文档》
Codable 是一个抽象类，用于将对象转换为 JSON 格式，并从 JSON 格式中反序列化对象。

toJson() 方法将对象转换为 JSON 格式。
fromJson(Map<String, dynamic> json) 方法从 JSON 格式中反序列化对象。
*/
abstract class Codable {
  Codable();

  Map<String, dynamic> toJson() => <String, dynamic>{};

  factory Codable.fromJson(Map<String, dynamic> json) {
    throw UnimplementedError();
  }
}
