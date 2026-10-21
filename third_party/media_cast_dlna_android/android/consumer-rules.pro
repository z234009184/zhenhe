# jUPnP 通过反射读取 UPnP 服务与动作模型，发布版必须保留这些元数据。
-keepattributes RuntimeVisibleAnnotations,RuntimeInvisibleAnnotations,AnnotationDefault
-keep class org.jupnp.** { *; }
-dontwarn org.eclipse.jetty.**
