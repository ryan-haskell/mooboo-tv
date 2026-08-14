port module Tizen.RemoteControl exposing (Key(..), subscriptions)

import Json.Decode as Decode



-- --- The Type-Safe remote keys matching Tizen hardware specifications ---


type Key
    = Back
    | Select
    | Up
    | Down
    | Left
    | Right
    | Play
    | Pause
    | FastForward
    | Rewind



-- --- Native Incoming Port ---


port remoteKeyReceiver : (String -> msg) -> Sub msg



-- --- Decoder Logic mapping JSON strings into structural Elm Variants ---


decodeKey : String -> Maybe Key
decodeKey rawString =
    case rawString of
        "Back" ->
            Just Back

        "Select" ->
            Just Select

        "Up" ->
            Just Up

        "Down" ->
            Just Down

        "Left" ->
            Just Left

        "Right" ->
            Just Right

        "Play" ->
            Just Play

        "Pause" ->
            Just Pause

        "FastForward" ->
            Just FastForward

        "Rewind" ->
            Just Rewind

        _ ->
            Nothing



-- --- Main Subscription Wrapper ---


subscriptions : (Key -> msg) -> Sub msg
subscriptions tagger =
    remoteKeyReceiver
        (\rawString ->
            case decodeKey rawString of
                Just exactKey ->
                    tagger exactKey

                Nothing ->
                    -- Silently bypass or map to an ignored fallback message if needed
                    tagger Select
        )
