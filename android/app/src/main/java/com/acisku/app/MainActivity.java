package com.acisku.app;

import android.os.Bundle;

import com.getcapacitor.BridgeActivity;

public class MainActivity extends BridgeActivity {

    @Override
    public void onCreate(Bundle savedInstanceState) {
        registerPlugin(AciskuWidgetPlugin.class);
        super.onCreate(savedInstanceState);
    }
}
