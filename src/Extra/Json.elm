module Extra.Json exposing (andMap)

import Json.Decode as Json


{-| Apply a decoder one at a time (kinda like mapN)
-}
andMap : Json.Decoder a -> Json.Decoder (a -> b) -> Json.Decoder b
andMap =
    Json.map2 (|>)
