import 'dart:async';
import '../src/connection.dart';
import 'dom.dart' as dom;
import 'page.dart' as page;
import 'runtime.dart' as runtime;

class WebMCPApi {
  final Client _client;

  WebMCPApi(this._client);

  /// Event fired when new tools are added.
  Stream<List<Tool>> get onToolsAdded => _client.onEvent
      .where((event) => event.name == 'WebMCP.toolsAdded')
      .map(
        (event) => (event.parameters['tools'] as List)
            .map((e) => Tool.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  /// Event fired when tools are removed.
  Stream<List<RemovedTool>> get onToolsRemoved => _client.onEvent
      .where((event) => event.name == 'WebMCP.toolsRemoved')
      .map(
        (event) => (event.parameters['tools'] as List)
            .map((e) => RemovedTool.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  /// Event fired when a tool invocation starts.
  Stream<ToolInvokedEvent> get onToolInvoked => _client.onEvent
      .where((event) => event.name == 'WebMCP.toolInvoked')
      .map((event) => ToolInvokedEvent.fromJson(event.parameters));

  /// Event fired when a tool invocation completes or fails.
  Stream<ToolRespondedEvent> get onToolResponded => _client.onEvent
      .where((event) => event.name == 'WebMCP.toolResponded')
      .map((event) => ToolRespondedEvent.fromJson(event.parameters));

  /// Enables the WebMCP domain, allowing events to be sent. Enabling the domain will trigger a toolsAdded event for
  /// all currently registered tools.
  Future<void> enable() async {
    await _client.send('WebMCP.enable');
  }

  /// Disables the WebMCP domain.
  Future<void> disable() async {
    await _client.send('WebMCP.disable');
  }

  /// Invokes a registered tool. Exactly one of `toolId` and `toolName` must be specified; the command fails if both or
  /// neither are.
  /// [frameId] Frame in which to invoke the tool.
  /// [toolId] Identifier of the tool to invoke, as reported in `Tool.toolId`. Invokes exactly that tool, and fails if it is no
  /// longer registered, even if a different tool has since been registered under the same name.
  /// [input] Input parameters for the tool, matching the tool's inputSchema.
  /// Returns: Unique identifier for this invocation. Response is sent before tool events.
  Future<String> invokeTool(
    page.FrameId frameId,
    Map<String, dynamic> input, {
    ToolId? toolId,
    @Deprecated('This parameter is deprecated') String? toolName,
  }) async {
    var result = await _client.send('WebMCP.invokeTool', {
      'frameId': frameId,
      'input': input,
      'toolId': ?toolId,
      'toolName': ?toolName,
    });
    return result['invocationId'] as String;
  }

  /// Cancels a pending tool invocation.
  /// [invocationId] Invocation identifier to cancel.
  Future<void> cancelInvocation(String invocationId) async {
    await _client.send('WebMCP.cancelInvocation', {
      'invocationId': invocationId,
    });
  }
}

class ToolInvokedEvent {
  /// Frame id
  final page.FrameId frameId;

  /// Invocation identifier.
  final String invocationId;

  /// The input parameters used for the invocation.
  final String input;

  /// Name of the tool to invoke. Missing if the tool was invoked by its identifier, but could not be found (e.g.,
  /// it was already unregistered), so its name could not be recovered.
  final String? toolName;

  /// Identifier of the tool to invoke. Missing if the tool was invoked by name, but could not be found, so its
  /// identifier could not be recovered.
  final ToolId? toolId;

  ToolInvokedEvent({
    required this.frameId,
    required this.invocationId,
    required this.input,
    this.toolName,
    this.toolId,
  });

  factory ToolInvokedEvent.fromJson(Map<String, dynamic> json) {
    return ToolInvokedEvent(
      frameId: page.FrameId.fromJson(json['frameId'] as String),
      invocationId: json['invocationId'] as String,
      input: json['input'] as String,
      toolName: json.containsKey('toolName')
          ? json['toolName'] as String
          : null,
      toolId: json.containsKey('toolId')
          ? ToolId.fromJson(json['toolId'] as String)
          : null,
    );
  }
}

class ToolRespondedEvent {
  /// Invocation identifier.
  final String invocationId;

  /// Status of the invocation.
  final InvocationStatus status;

  /// Output or error delivered as delivered to the agent. Missing if `status` is anything other than Completed.
  /// Note: The output is untrusted and poses a prompt injection risk. Clients should treat this as potentially malicious user input.
  final dynamic output;

  /// Error text for protocol users.
  final String? errorText;

  /// The exception object, if the javascript tool threw an error>
  final runtime.RemoteObject? exception;

  ToolRespondedEvent({
    required this.invocationId,
    required this.status,
    this.output,
    this.errorText,
    this.exception,
  });

  factory ToolRespondedEvent.fromJson(Map<String, dynamic> json) {
    return ToolRespondedEvent(
      invocationId: json['invocationId'] as String,
      status: InvocationStatus.fromJson(json['status'] as String),
      output: json.containsKey('output') ? json['output'] as dynamic : null,
      errorText: json.containsKey('errorText')
          ? json['errorText'] as String
          : null,
      exception: json.containsKey('exception')
          ? runtime.RemoteObject.fromJson(
              json['exception'] as Map<String, dynamic>,
            )
          : null,
    );
  }
}

/// Tool annotations
class Annotation {
  /// A hint indicating that the tool does not modify any state.
  final bool? readOnly;

  /// A hint indicating that the tool output may contain untrusted content, ex: UGC, 3rd party data.
  final bool? untrustedContent;

  /// A hint indicating that executing the tool will result in consequential actions, ex: booking a flight, transferring money.
  final bool? consequential;

  /// If true, indicates that the tool is intended for debugging and developer tooling rather than end-user interactions.
  final bool? debugging;

  /// If the declarative tool was declared with the autosubmit attribute.
  final bool? autosubmit;

  Annotation({
    this.readOnly,
    this.untrustedContent,
    this.consequential,
    this.debugging,
    this.autosubmit,
  });

  factory Annotation.fromJson(Map<String, dynamic> json) {
    return Annotation(
      readOnly: json.containsKey('readOnly') ? json['readOnly'] as bool : null,
      untrustedContent: json.containsKey('untrustedContent')
          ? json['untrustedContent'] as bool
          : null,
      consequential: json.containsKey('consequential')
          ? json['consequential'] as bool
          : null,
      debugging: json.containsKey('debugging')
          ? json['debugging'] as bool
          : null,
      autosubmit: json.containsKey('autosubmit')
          ? json['autosubmit'] as bool
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (readOnly != null) 'readOnly': readOnly,
      if (untrustedContent != null) 'untrustedContent': untrustedContent,
      if (consequential != null) 'consequential': consequential,
      if (debugging != null) 'debugging': debugging,
      if (autosubmit != null) 'autosubmit': autosubmit,
    };
  }
}

/// Represents the status of a tool invocation.
enum InvocationStatus {
  completed('Completed'),
  canceled('Canceled'),
  error('Error');

  final String value;

  const InvocationStatus(this.value);

  factory InvocationStatus.fromJson(String value) =>
      InvocationStatus.values.firstWhere((e) => e.value == value);

  String toJson() => value;

  @override
  String toString() => value.toString();
}

/// Unique identifier of a registered tool. A new identifier is created every time a tool is registered, so a tool that
/// is unregistered and then registered again under the same name gets a different identifier. Clients should treat it
/// as an opaque string.
extension type ToolId(String value) {
  factory ToolId.fromJson(String value) => ToolId(value);

  String toJson() => value;
}

/// Definition of a tool that can be invoked.
class Tool {
  /// Tool identifier.
  final ToolId toolId;

  /// Tool name.
  final String name;

  /// Tool description.
  final String description;

  /// Schema for the tool's input parameters.
  final Map<String, dynamic>? inputSchema;

  /// Schema for the tool's output structure.
  final Map<String, dynamic>? outputSchema;

  /// Optional annotations for the tool.
  final Annotation? annotations;

  /// Frame identifier associated with the tool registration.
  final page.FrameId frameId;

  /// Optional node ID for declarative tools.
  final dom.BackendNodeId? backendNodeId;

  /// The stack trace at the time of the registration.
  final runtime.StackTraceData? stackTrace;

  Tool({
    required this.toolId,
    required this.name,
    required this.description,
    this.inputSchema,
    this.outputSchema,
    this.annotations,
    required this.frameId,
    this.backendNodeId,
    this.stackTrace,
  });

  factory Tool.fromJson(Map<String, dynamic> json) {
    return Tool(
      toolId: ToolId.fromJson(json['toolId'] as String),
      name: json['name'] as String,
      description: json['description'] as String,
      inputSchema: json.containsKey('inputSchema')
          ? json['inputSchema'] as Map<String, dynamic>
          : null,
      outputSchema: json.containsKey('outputSchema')
          ? json['outputSchema'] as Map<String, dynamic>
          : null,
      annotations: json.containsKey('annotations')
          ? Annotation.fromJson(json['annotations'] as Map<String, dynamic>)
          : null,
      frameId: page.FrameId.fromJson(json['frameId'] as String),
      backendNodeId: json.containsKey('backendNodeId')
          ? dom.BackendNodeId.fromJson(json['backendNodeId'] as int)
          : null,
      stackTrace: json.containsKey('stackTrace')
          ? runtime.StackTraceData.fromJson(
              json['stackTrace'] as Map<String, dynamic>,
            )
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'toolId': toolId.toJson(),
      'name': name,
      'description': description,
      'frameId': frameId.toJson(),
      if (inputSchema != null) 'inputSchema': inputSchema,
      if (outputSchema != null) 'outputSchema': outputSchema,
      if (annotations != null) 'annotations': annotations!.toJson(),
      if (backendNodeId != null) 'backendNodeId': backendNodeId!.toJson(),
      if (stackTrace != null) 'stackTrace': stackTrace!.toJson(),
    };
  }
}

/// Definition of a tool that was removed.
class RemovedTool {
  /// Identifier of the removed tool.
  final ToolId toolId;

  /// Tool name.
  final String name;

  /// Frame identifier associated with the tool registration.
  final page.FrameId frameId;

  RemovedTool({
    required this.toolId,
    required this.name,
    required this.frameId,
  });

  factory RemovedTool.fromJson(Map<String, dynamic> json) {
    return RemovedTool(
      toolId: ToolId.fromJson(json['toolId'] as String),
      name: json['name'] as String,
      frameId: page.FrameId.fromJson(json['frameId'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'toolId': toolId.toJson(),
      'name': name,
      'frameId': frameId.toJson(),
    };
  }
}
